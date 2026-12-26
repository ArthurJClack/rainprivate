"""Hair, by the cuts of data/pop/gen/look.json, in the space of the head bone like what is worn on it (wear.py): locks that run
over the skull from the crown. Built with the front to +z and turned. Role a = its color. src/view/person_mesh.gd still draws
what shows under a hat, and everyone far away.
"""
import math

from mathutils import Vector

from kit import FABRIC, Mat, PLASTIC
from . import model

HAIR = Mat("rawwood", "ffffff", role="a", scale=.22, wear=0)      # its grain runs along a lock
S, C, R = math.sin, math.cos, math.radians
MID, SIZE = Vector((0, .112, 0)), Vector((.0845, .1225, .1025))
CROWN = Vector((0, S(R(66)), -C(R(66))))               # where it all starts
AHEAD = Vector((0, C(R(66)), S(R(66))))
LINE = [[0, 47], [28, 45], [48, 36], [62, 14], [74, -6], [84, 2], [98, 6], [112, -14], [140, -34], [180, -40]]


def cut(name, count=1):
    def deco(fn):
        @model("hair", name, count)
        def made(k, n):
            k.floor = False
            k.push((0, 0, 0), (0, 180, 0))
            fn(k, n)
            k.pop()
        return fn
    return deco


def way(th, phi):
    """The direction th degrees from the crown; phi = 0 runs to the forehead, 90 to their left."""
    return CROWN * C(R(th)) + (AHEAD * C(R(phi)) + Vector((1, 0, 0)) * S(R(phi))) * S(R(th))


def on(d, lift=0.0):
    p = Vector((d.x * SIZE.x, d.y * SIZE.y, d.z * SIZE.z))
    n = Vector((d.x / SIZE.x, d.y / SIZE.y, d.z / SIZE.z)).normalized()
    return MID + p + n * lift


def edge(a, back=0.0):
    """How low hair grows, in degrees up from the middle, a degrees from the front. back: how far it has gone in front."""
    a = abs((a + 180) % 360 - 180)
    for p, q in zip(LINE, LINE[1:]):
        if a <= q[0]:
            e = p[1] + (q[1] - p[1]) * (a - p[0]) / (q[0] - p[0])
            break
    return e + back * max(1 - a / 75, 0) if back else e


def grows(d, back=0.0, more=0.0):
    a, e = math.degrees(math.atan2(d.x, d.z)), math.degrees(math.asin(max(min(d.y, 1), -1)))
    return e > edge(a, back) - more


def reach(phi, back=0.0):
    """How far from the crown it goes that way."""
    t = 8
    while t < 150 and grows(way(t, phi), back):
        t += 2
    return t


def cap(k, off, mat, back=0.0, rough=0.0, n=44, m=14, wave=0.0):
    """The skin of hair the locks lie on."""
    n, m = (max(int(q * (1, .6, .4)[k.lod]), 5) for q in (n, m))
    v, f = [on(CROWN, off)], []
    for j in range(1, m + 1):
        for i in range(n):
            phi = 360 * i / n
            t = reach(phi, back) * j / m
            q = off + (k.r.uniform(-rough, rough) if j < m else -off * .75) + wave * S(phi * .30 + t * .2) * S(t * .11 + phi * .07)
            v.append(on(way(t, phi), q))
    for i in range(n):
        f.append((0, 1 + i, 1 + (i + 1) % n))
        for j in range(m - 1):
            a, b = 1 + j * n + i, 1 + j * n + (i + 1) % n
            f.append((a, a + n, b + n, b))
    k.add(v, f, mat, angle=80, outward=True)


def grain(k, first):
    """Turns the grain of the locks drawn since so that it runs along them, and their faces out."""
    for i in range(first, len(k.f)):
        q = k.f[i]
        k.f[i] = (q[0][::-1], [(b, a) for a, b in q[1]][::-1], *q[2:])


def lock(k, pts, wide, thick=.4, tone=1.0, fine=0, tip=.12, root=.55, sides=5):
    """Wide in the middle, thin at the end, flat on what it lies on."""
    if k.skip(fine):
        return
    p = [Vector(q) for q in pts]
    if k.lod:
        p = p[::2] + ([p[-1]] if len(p) % 2 == 0 else [])
    m, sides = len(p), (sides, 4, 3)[k.lod]
    rings = []
    for i in range(m):
        t = i / (m - 1)
        d = (p[min(i + 1, m - 1)] - p[max(i - 1, 0)]).normalized()
        o = p[i] - Vector((0, min(p[i].y, .112), 0))
        o = (o - d * o.dot(d)).normalized()
        w = d.cross(o)
        r = wide * (root + (1 - root) * min(t * 3, 1)) * (1 if t < .55 else 1 - (1 - tip) * ((t - .55) / .45) ** 1.6)
        rings.append([p[i] + (w * C(math.tau * j / sides) + o * S(math.tau * j / sides) * thick) * r for j in range(sides)])
    first = len(k.f)
    k.loft(rings, HAIR.shade(.35 + .65 * tone), angle=75, caps=False)
    grain(k, first)


def shingles(k, long, wide, lift, back=0.0, swirl=0.0, gap=11, front=None, rough=1.0, th0=6, over=0.0, thick=.4):
    """Short hair: row over row, away from the crown."""
    t = th0
    row = 0
    while t < 140:
        many = max(int(S(R(min(t + long * .5, 100))) * 6.283 * .1 / (wide * 1.45)), 5)
        for i in range(many):
            phi = 360 * (i + .5 * (row % 2) + k.r.uniform(-.25, .25)) / many
            r = k.r.random()
            l = long * k.r.uniform(.8, 1.4)
            if not grows(way(t, phi), back):
                continue
            far = min(t + l, reach(phi, back) + over)
            if far - t < long * .25:
                continue
            up = lift * k.r.uniform(.6, 1.3)
            sw = (swirl(phi) if callable(swirl) else swirl) + k.r.uniform(-8, 8) * rough
            pts = []
            for q in range(5):
                u = q / 4
                d = way(t + (far - t) * u, phi + sw * u)
                h = .002 + up * S(math.pi * min(.15 + u * .85, 1)) + .0015
                if front:
                    h += front(d, u, phi)
                pts.append(on(d, h))
            lock(k, pts, wide * k.r.uniform(.75, 1.25), thick, .45 + .55 * r, 0 if row % 3 == 0 and i % 2 == 0 else (2 if i % 2 else 1), sides=3)
        t += gap
        row += 1


@cut("short", 3)
def short(k, n):
    """Looks: swept to one side, up in front, with a part."""
    if n == 0:
        cap(k, .006, HAIR.shade(.6))
        shingles(k, 36, .0078, .010, swirl=lambda p: 34 if abs((p + 180) % 360 - 180) < 100 else 6, over=5)
    elif n == 1:
        cap(k, .006, HAIR.shade(.6))
        rise = lambda d, u, p: max(d.z - .28, 0) * max(d.y - .45, 0) * .115 * (.35 + u)
        shingles(k, 34, .0076, .009, swirl=10, front=rise)
    else:
        cap(k, .006, HAIR.shade(.6))
        shingles(k, 32, .0074, .006, swirl=4)
        for i in range(26):                            # over from the part
            z = -.045 + i * .0048
            u0 = Vector((-.040 / SIZE.x, 0, z / SIZE.z))
            u0.y = math.sqrt(max(1 - u0.x ** 2 - u0.z ** 2, .05))
            for s, l in ((1, 104), (-1, 34)):
                pts = []
                for q in range(8):
                    a = R(s * l * q / 7)
                    d = Vector((u0.x * C(a) + u0.y * S(a), u0.y * C(a) - u0.x * S(a), u0.z + (.10 * q / 7 if z > .02 else -.02 * q / 7))).normalized()
                    pts.append(on(d, .006 + .012 * S(math.pi * (q + .6) / 8) * (1 if s > 0 else .5)))
                lock(k, pts, k.r.uniform(.0085, .012), .45, k.r.uniform(.55, 1), 0 if i % 3 == 0 else 1 + i % 2)


@cut("buzz")
def buzz(k, n):
    cap(k, .0035, HAIR.shade(.8), rough=.0005, n=56, m=20)


@cut("crop", 2)
def crop(k, n):
    """Looks: brushed forward, cropped close at the sides."""
    cap(k, .005, HAIR.shade(.6))
    shingles(k, 22, .0062, .0060, gap=9, over=3) if n == 0 else shingles(k, 25, .0066, .0050, gap=10, swirl=-18, over=2, front=lambda d, u, p: .010 * max(d.y - .55, 0) * (.5 + u))


@cut("receding", 2)
def receding(k, n):
    """Looks: what is left around the sides, the same with some of it combed over."""
    back = 62
    many = 46
    for row, (hi, lo) in enumerate(((26, 4), (14, -12), (2, -30))):
        for i in range(many):
            a = 58 + (360 - 116) * (i + .5 * (row % 2)) / many
            e0, e1 = hi + k.r.uniform(-4, 4) - (10 if abs((a + 180) % 360 - 180) < 75 else 0), edge(a) - 1 + max(lo - edge(a), 0)
            if e0 - e1 < 6:
                continue
            pts = []
            for q in range(5):
                e, b = R(e0 + (e1 - e0) * q / 4), R(a + (6 if a < 180 else -6) * q / 4)
                pts.append(on(Vector((S(b) * C(e), S(e), C(b) * C(e))), .002 + .007 * S(math.pi * (q + .8) / 5)))
            lock(k, pts, k.r.uniform(.0070, .0105), .45, k.r.uniform(.55, 1), 0 if i % 2 == 0 else 1)
    for i in range(12 if n else 0):
        z = -.030 + i * .0065
        pts = []
        for q in range(9):
            x = -.92 + 1.80 * q / 8
            d = Vector((x * .92, math.sqrt(max(1 - (x * .92) ** 2 - (z / SIZE.z) ** 2, .02)), z / SIZE.z + .05 * S(q * .5))).normalized()
            pts.append(on(d, .0030))
        lock(k, pts, .0030, .35, k.r.uniform(.6, 1), i % 2 * 2)


def spring(p, d, out, r, turns, long, n):
    """A curl from p along d."""
    side = d.cross(out).normalized()
    up = side.cross(d).normalized()
    return [p + d * long * i / n + (side * C(math.tau * turns * i / n) + up * S(math.tau * turns * i / n)) * r * min(.4 + 2 * i / n, 1) for i in range(n + 1)]


@cut("curly", 2)
def curly(k, n):
    """Looks: loose curls, tight ones on top of short sides."""
    cap(k, .012 if n == 0 else .007, HAIR.shade(.45), rough=.004)
    for i in range((190, 170)[n]):
        # Spread evenly: a sunflower from the crown down.
        t = math.degrees(math.acos(1 - 1.62 * (i + .5) / (190, 170)[n])) * (1 if n == 0 else .95)
        phi = i * 137.5
        d = way(t, phi)
        if not grows(d, 0, 2) or n and (d.y < .30):
            continue
        go = (way(t + 6, phi + k.r.uniform(-20, 20)) - d).normalized()
        out = on(d, .01) - on(d)
        r = k.r.uniform(.0085, .0125) if n == 0 else k.r.uniform(.0070, .0095)
        k.tube(spring(on(d, .010 + k.r.uniform(0, .006)), (go + out.normalized() * k.r.uniform(.1, .9)).normalized(), out, r, 1.7, k.r.uniform(.026, .040), 9), [.0042, .0046, .0046, .0044, .0040, .0030, .0018], HAIR.shade(k.r.uniform(.5, 1)), 4, fine=0 if i % 4 == 0 else 1)
    if n:
        shingles(k, 13, .0070, .004, gap=9, th0=48)


@cut("afro", 2)
def afro(k, n):
    """Looks: round, taller on top."""
    big = (.048, .040)[n]
    many, rows = ((58, 26), (26, 12), (14, 8))[k.lod]
    v, f = [on(CROWN, big)], []
    for j in range(1, rows + 1):
        for i in range(many):
            phi = 360 * i / many
            t = reach(phi) * j / rows
            d = way(t, phi)
            u = j / rows
            puff = big * (1 - u ** 5) * (1 + (.55 * max(d.y, 0) ** 2 if n else .1 * d.y)) + (.004 if u < 1 else 0)
            v.append(on(d, puff + (k.r.uniform(-.0052, .0052) if k.lod == 0 and u < 1 else k.r.uniform(-.002, .002))))
    for i in range(many):
        f.append((0, 1 + i, 1 + (i + 1) % many))
        for j in range(rows - 1):
            a, b = 1 + j * many + i, 1 + j * many + (i + 1) % many
            f.append((a, a + many, b + many, b))
    k.add(v, f, HAIR.shade(.7).of(scale=.08), angle=28, outward=True)


def falls(k, low, wide, many, curve, spread=1.0, back=.0, wavy=0.0, part=.012):
    """Long hair: over the skull from the part, then straight down. low(a) = where it ends; curve = m its ends turn in."""
    for i in range(many):
        s = 1 if i % 2 else -1
        a = 34 + 146 * ((i // 2 + .5) / (many // 2)) ** .9             # where it comes past the edge of the head
        e = R(a * s)
        z0 = .070 - .150 * (i // 2) / (many // 2)                      # from the part
        top = Vector((part * .5, 0, z0))
        end = low(a) + k.r.uniform(-.012, .012)
        bulge = .012 + .004 * k.r.random()
        rim = Vector((S(e) * (SIZE.x + bulge) * spread, .118, C(e) * (SIZE.z + bulge) * spread - .004))
        pts = []
        for q in range(5):                             # over the skull
            u = q / 4
            d = Vector((top.x / SIZE.x + (S(e) - top.x / SIZE.x) * S(u * math.pi / 2), 0, z0 / SIZE.z + (C(e) - z0 / SIZE.z) * u))
            y = math.sqrt(max(1 - d.x ** 2 - d.z ** 2, 0)) if q < 4 else .05
            pts.append(on(Vector((d.x, y, d.z)).normalized(), .006 + (bulge - .006) * u))
        for q in range(1, 8):
            u = q / 7
            y = rim.y + (end - rim.y) * u
            f = 1 + .06 * S(math.pi * u) - curve * u ** 4
            back_ = -.022 * u if y < .02 else 0        # over the shoulders
            pts.append(Vector((rim.x * f + wavy * S(u * 11 + i), y, rim.z * f + back_ + wavy * C(u * 9 + i * 2))))
        lock(k, pts, wide * k.r.uniform(.8, 1.25), .42, k.r.uniform(.5, 1), 0 if i % 4 < 2 else 1 + (i % 8 > 5), .30, .5)


def curtain(k, end, spread, curve, a0=44):
    """What closes the gaps between locks, down the sides and the back."""
    n, m = ((30, 7), (16, 4), (10, 3))[k.lod]
    v, f = [], []
    for j in range(m + 1):
        u = j / m
        for i in range(n + 1):
            a = a0 + (360 - 2 * a0) * i / n
            y = .125 + (end(abs((a + 180) % 360 - 180)) + .012 - .125) * u
            q = (1 + .05 * S(math.pi * u) - curve * u ** 4) * spread
            v.append(Vector((S(R(a)) * (SIZE.x + .007) * q, y, C(R(a)) * (SIZE.z + .007) * q - .004 - (.022 * u if y < .02 else 0))))
    for j in range(m):
        for i in range(n):
            p = j * (n + 1) + i
            f.append((p, p + n + 1, p + n + 2, p + 1))
    k.add(v, [q[::-1] for q in f] + [tuple(q) for q in f], HAIR.shade(.42), angle=80)


@cut("long", 3)
def long(k, n):
    """Looks: straight, wavy, with a fringe."""
    low = lambda a: -.085 - .055 * max((a - 60) / 120, 0) - (.02 if n == 1 else 0)
    cap(k, .007, HAIR.shade(.5))
    curtain(k, low, 1.02, .0)
    falls(k, low, .0135 if n != 1 else .0120, 88, .02, 1.02, wavy=.0055 if n == 1 else .0008, part=(.012, -.030, 0)[n])
    if n == 2:
        fringe(k)


def fringe(k):
    for i in range(24):
        a = -44 + 88 * i / 23
        pts = []
        for q in range(6):
            e = R(74 - 47 * q / 5)
            b = R(a * (.75 + .25 * q / 5))
            pts.append(on(Vector((S(b) * C(e), S(e), C(b) * C(e))), .010 + .008 * S(math.pi * q / 5.5)))
        lock(k, pts, .0085, .45, k.r.uniform(.55, 1), 0 if i % 2 else 1, .35)


@cut("bob", 3)
def bob(k, n):
    """Looks: turned in at the ends, with a fringe, a shaggy one."""
    low = lambda a: (.012, .020, .000)[n] - .010 * max((a - 60) / 120, 0) * (1 if n != 1 else -2)
    cap(k, .007, HAIR.shade(.5))
    curtain(k, low, 1.05, (.16, .14, .0)[n])
    falls(k, low, .0130 if n < 2 else .0100, 84, (.18, .16, -.06)[n], 1.05, wavy=.004 if n == 2 else 0, part=(-.034, 0, .010)[n])
    if n == 1:
        fringe(k)


def pulled(k, to, back=0.0, many=54):
    """Tight over the skull from the edge to where it is tied."""
    cap(k, .004, HAIR.shade(.6))
    end = (to - MID)
    end = Vector((end.x / SIZE.x, end.y / SIZE.y, end.z / SIZE.z)).normalized()
    for i in range(many):
        a = 360 * i / many
        e = edge(a) + 1
        d = Vector((S(R(a)) * C(R(e)), S(R(e)), C(R(a)) * C(R(e))))
        pts = []
        for q in range(8):
            u = q / 7
            pts.append(on((d * (1 - u) + end * u).normalized(), .002 + .006 * S(math.pi * min(u * .7 + .1, 1)) + .006 * u ** 3))
        lock(k, pts, .0098, .32, k.r.uniform(.6, 1), 0 if i % 3 == 0 else 1 + i % 2, .45, .35)


@cut("pony", 3)
def pony(k, n):
    """Looks: straight, wavy, a braid."""
    to = Vector((0, .160, -.112)) if n != 2 else Vector((0, .110, -.116))
    pulled(k, to)
    k.lathe([(.013, -.007), (.017, -.005), (.018, 0), (.017, .005), (.013, .007)], to + Vector((0, .002, -.008)), FABRIC.of(("1c1c22", "7c2d3a", "2f4d66")[n]), (90, 0, 0), 14)
    if n < 2:
        for i in range(17):
            a, r = math.tau * i / 17 * 3, .012 * math.sqrt(i / 17)
            pts = []
            for q in range(9):
                u = q / 8
                pts.append(to + Vector((C(a) * r * (1 + 1.8 * S(math.pi * min(u * 1.1, 1)) ** .8), .014 * S(math.pi * min(u * 3, 1)) - .255 * u ** 1.25 + S(a) * r * .8, -.012 - .058 * S(math.pi * min(.12 + u * .62, 1)) + S(a) * r * .8))
                           + Vector((S(u * 11 + i) * .005, 0, C(u * 10 + i) * .004)) * n)
            lock(k, pts, .0085, .7, k.r.uniform(.5, 1), 0 if i % 2 == 0 else 1, .15, .6)
    else:
        for i in range(11):                            # over and under
            y, r = to.y - .012 - i * .0205, .0175 * (1 - .05 * i)
            for s in (-1, 1):
                if k.lod == 2 and i % 2:
                    continue
                p = Vector((s * r * .42, y - (.010 if s > 0 else 0), -.128 - .006 * S(i * .3)))
                k.ball(r * .74, p, HAIR.shade(k.r.uniform(.6, 1)), 10, 0, (1, 1.35, .85), (0, 0, s * 32))
        y = to.y - .012 - 11 * .0205
        k.cyl(.0065, .008, (0, y, -.128), FABRIC.of("2f4d66"), sides=10, fine=1)
        for i in range(5):
            lock(k, [(0, y, -.128), (.003 * (i - 2), y - .018, -.130), (.005 * (i - 2), y - .036, -.126)], .0045, .6, .8, 1)


@cut("bun", 3)
def bun(k, n):
    """Looks: high and neat, low at the neck, a messy one."""
    to = (Vector((0, .222, -.070)), Vector((0, .085, -.112)), Vector((0, .226, -.052)))[n]
    pulled(k, to)
    out = Vector((0, to.y - .112, to.z)).normalized()
    side = Vector((1, 0, 0))
    up = side.cross(out)
    r = (.030, .031, .034)[n]
    mid = to + out * (r * .62)
    k.ball(r * .86, mid, HAIR.shade(.5), 14)
    for i in range((9, 9, 16)[n]):                     # wound around
        t = i / (9, 9, 16)[n]
        if n < 2:
            h = r * (1.0 - 1.9 * t)
            q = math.sqrt(max(r * r - h * h, 0)) * .98
            ring = [mid + out * (h + .002 * S(a / 40)) + (side * C(R(a)) + up * S(R(a))) * (q + .001) for a in range(i * 40, i * 40 + 361, 24)]
            k.tube(ring, .0066, HAIR.shade(k.r.uniform(.6, 1)), 5, fine=i % 2)
        else:
            ax = Vector((k.r.uniform(-1, 1), k.r.uniform(-1, 1), k.r.uniform(-1, 1))).normalized()
            b = ax.cross(out).normalized()
            c = ax.cross(b)
            ring = [mid + (b * C(R(a)) + c * S(R(a))) * (r * k.r.uniform(.92, 1.10)) for a in range(0, k.r.randint(200, 340), 26)]
            lock(k, ring, .0066, .7, k.r.uniform(.55, 1), i % 2, .2)
    k.tube([mid - out * r * .75 + (side * C(R(a)) + up * S(R(a))) * r * .74 for a in range(0, 360, 24)], .0038, FABRIC.of(("1c1c22", "26231f", "8a5a2a")[n]), 6, close=True, fine=1)
    if n == 1:
        k.tube([mid + side * -.046 + out * .012 + up * .012, mid + side * .046 + out * .016 - up * .010], [.0016, .0022, .0030], PLASTIC.of("5a2f1c"), 6, fine=1)
    if n == 2:
        for s in (-1, 1):                              # strands that got away
            lock(k, [on(Vector((s * .72, .62, .52)).normalized(), .004), (s * .078, .130, .068), (s * .083, .085, .062), (s * .078, .045, .056)], .0042, .5, .9, 1)


@cut("mohawk", 2)
def mohawk(k, n):
    """Looks: spikes, a fan."""
    cap(k, .0025, HAIR.shade(.75), rough=.0004)
    for i in range(19):
        a = R(58 + 150 * i / 18)                       # from the forehead over the top to the neck
        d = Vector((0, S(a), C(a)))
        big = (.075 if n == 0 else .062) * (.55 + .45 * S(math.pi * min((i + 3) / 17, 1)))
        p, out = on(d, .001), (on(d, .01) - on(d)).normalized()
        for j in range(3 if n == 0 else 4):
            x = (j - (1 if n == 0 else 1.5)) * .0085
            lean = Vector((x * (.4 if n == 0 else 1.6) + k.r.uniform(-.006, .006), 0, 0))
            gather = Vector((0, 0, .010 * S(i * 2.1))) if n == 0 else Vector()
            pts = [p + Vector((x, 0, 0)), p + Vector((x, 0, 0)) + out * big * .4 + lean * .3, p + Vector((x * .6, 0, 0)) + out * big * .75 + lean * .6 + gather * .6, p + out * big * k.r.uniform(.95, 1.1) + lean + gather]
            lock(k, pts, .0105 if n == 0 else .0085, .8, k.r.uniform(.6, 1), 0 if j % 2 == 0 else 1, .10, .9)


@cut("locs", 3)
def locs(k, n):
    """Looks: down, tied back, short ones."""
    cap(k, .006, HAIR.shade(.45), rough=.001)
    tone = HAIR.of(scale=.10)
    many = (46, 40, 54)[n]
    for i in range(many):
        r = k.r.uniform(.0060, .0078)
        if n == 1:
            a = 360 * i / many
            e = edge(a) + 2 + 14 * (i % 2)
            d, end = Vector((S(R(a)) * C(R(e)), S(R(e)), C(R(a)) * C(R(e)))), Vector((0, .25, -.97))
            pts = [on((d * (1 - u) + end * u).normalized(), .006 + .008 * u) for u in (0, .25, .5, .75, .97)]
            q = Vector((C(i * 2.4), 0, S(i * 2.4))) * .021 * math.sqrt((i + 1) / many)
            low = -.070 - .05 * k.r.random()
            pts += [Vector((q.x * f, y, -.135 + q.z * f)) for f, y in ((1.1, .125), (1.7, .06), (2.0, 0), (2.0, low * .6), (1.9, low))]
        else:
            t = 14 + 78 * ((i % 23) / 22 if n == 0 else math.sqrt((i + .5) / many))
            phi = (i * 137.5) % 360
            if n == 0:
                phi = 38 + (360 - 76) * ((i * .618) % 1)
                t = 24 + 46 * ((i * .37) % 1)
            d = way(t, phi)
            a = math.atan2(d.x, d.z)
            if abs(math.degrees(a)) < 48 and n == 0:
                a = math.copysign(R(48 + 20 * k.r.random()), a if a else 1)
            w = 1.14 + .10 * k.r.random()
            rim = Vector((S(a) * SIZE.x * w, .13, C(a) * SIZE.z * w - .004))
            low = (-.090 - .05 * k.r.random() - .02 * (abs(a) > 1.6)) if n == 0 else .055 + .04 * k.r.random()
            p0, p1 = on(d, .004), on((d + Vector((S(a) * .5, -.05, C(a) * .5))).normalized(), .018)
            if n == 2 and rim.z > .055:
                rim.z, low = .098, .165
            pts = [p0, (p0 + p1) / 2 + Vector((0, .006, 0)), p1, rim]
            pts += [rim + Vector((rim.x * .06 * u, (low - rim.y) * u, rim.z * .05 * u - (.020 * u if low < 0 else 0))) for u in (.25, .5, .75, 1)]
        path = []
        for a, b in zip(pts, pts[1:]):
            path += [Vector(a).lerp(Vector(b), u) for u in ((0, .5) if k.lod < 2 else (0,))]
        path.append(Vector(pts[-1]))
        k.tube(path, [r * (1 + .16 * (q % 2)) for q in range(len(path) - 1)] + [r * .6], tone.shade(k.r.uniform(.5, 1)), 6, fine=0 if i % 3 else (0 if i % 2 else 1))
        if i % 9 == 4 and n != 2:                      # a ring on one here and there
            k.cyl(r * 1.35, .008, path[-4], Mat("chrome", "c99a45"), sides=10, fine=1)
    if n == 1:
        k.lathe([(.022, -.008), (.027, -.005), (.028, 0), (.027, .005), (.022, .008)], (0, .128, -.128), FABRIC.of("6b3324"), (55, 0, 0), 14)
