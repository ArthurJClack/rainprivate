"""What people wear below the head: armor, belts, neckwear, badges, packs. Each hangs on one bone; heights here are those of the
rest pose of src/view/person_mesh.gd (feet at 0), `gear` moves them into the space of the bone. Built with the front to +z and
turned, so that files look to -z like people do: their right hand is at -x here. Everything lies on BODY, somebody of normal
build in a shirt; src/view/gear.gd makes it as wide and deep as whoever wears it. Role a = the color it comes in.
"""
import math

from mathutils import Vector

from kit import CHROME, FABRIC, GRIP, KNIT, LEATHER, PAINT, PLASTIC, RUBBER, STEEL, WOOD
from . import model
from .signs import ci
from .signs import sm as flat_sm
from .wear import shell, spot

WEB, WOOL, PAINTED = FABRIC.of("ffffff", role="a"), KNIT.of("ffffff", role="a"), CHROME.of("ffffff", role="a")
BLACK, NYLON, DARK = PLASTIC.of("101113"), FABRIC.of("17181b"), LEATHER.of("131315")
BRASS, SILVER = CHROME.of("d8a94a"), CHROME.of("d5d8dc")
BONES = {"hips": .95, "chest": 1.26}
S, C, R = math.sin, math.cos, math.radians
#        height, half width, half depth, how far back
BODY = [[.86, .188, .140, 0], [.90, .186, .136, 0], [.985, .181, .131, 0], [1.13, .176, .126, 0], [1.28, .195, .136, -.004], [1.39, .202, .128, 0], [1.455, .168, .104, .005], [1.505, .083, .080, .012], [1.53, .078, .078, .013]]


def sm(pts, n=4, close=False):
    """A smooth line through the points, in the plane or in space."""
    if len(pts[0]) == 2:
        return flat_sm(pts, n, close)
    a, b = flat_sm([p[:2] for p in pts], n, close), flat_sm([(p[2], 0) for p in pts], n, close)
    return [(p[0], p[1], q[0]) for p, q in zip(a, b)]


def gear(name, bone, count=1):
    def deco(fn):
        @model("gear", name, count)
        def made(k, n):
            k.floor = False
            k.push((0, -BONES[bone], 0), (0, 180, 0))
            fn(k, n)
            k.pop()
        return fn
    return deco


def on(y, a, out=0.0):
    return Vector(spot(BODY, y, a, out))


def front(x, y, out=0.0, back=False):
    """The point of the body at x, y, seen from the front."""
    rows = BODY
    for p, q in zip(rows, rows[1:]):
        if p[0] <= y <= q[0]:
            t = (y - p[0]) / (q[0] - p[0])
            w, d, z = (p[e] + (q[e] - p[e]) * t for e in (1, 2, 3))
            break
    else:
        _, w, d, z = rows[0] if y < rows[0][0] else rows[-1]
    f = d * math.sqrt(max(1 - (x / w) ** 2, .02)) + out
    return Vector((x, y, (-f if back else f) - z))


def strap(k, pts, wide, thick, mat, out=None, fine=0, close=False, stitch=None):
    """A flat band along points. out(p) = which way its flat side looks (default: away from the middle of the body)."""
    if k.skip(fine):
        return
    p = [Vector(q) for q in pts]
    step = 1 if len(p) < 6 else (1, 2, 3)[k.lod]
    keep = p[::step]
    if not close and (len(p) - 1) % step:
        keep.append(p[-1])
    p, m = keep, len(keep)
    rings = []
    for i in range(m):
        a, b = p[(i - 1) % m] if close or i else p[i], p[(i + 1) % m] if close or i < m - 1 else p[i]
        d = (b - a).normalized()
        o = Vector(out(p[i])) if out else Vector((p[i].x, 0, p[i].z))
        o = (o - d * o.dot(d)).normalized()
        w = d.cross(o)
        h, t = wide / 2, thick
        rings.append([p[i] + w * x + o * y for x, y in ((-h, 0), (h, 0), (h, t * .7), (h * .86, t), (-h * .86, t), (-h, t * .7))])
    if close:
        rings.append(rings[0])
    k.loft(rings, mat, caps=not close, angle=30)
    if stitch and k.lod == 0:
        for s in (-.72, .72):
            line = []
            for r in rings:
                mid, side = (r[3] + r[4]) / 2, (r[3] - r[4]) / 2
                line.append(mid + side * s)
            k.tube(line, .0006, stitch, 3, fine=1)


def band(y, a0=0, a1=360, out=0.0, n=40, tilt=0.0):
    m = max(int(n * abs(a1 - a0) / 360), 2)
    return [on(y + tilt * C(R(a0 + (a1 - a0) * i / m)), a0 + (a1 - a0) * i / m, out) for i in range(m if abs(a1 - a0) > 359 else m + 1)]


def at_body(k, y, a, fn, out=0.0, lean=0.0):
    """fn draws something that stands off the body toward +z."""
    p, q = on(y - .02, a, out), on(y + .02, a, out)
    way = Vector((S(R(a)) / .19, 0, C(R(a)) / .13))
    tilt = math.degrees(math.atan2(Vector((p.x - q.x, 0, p.z - q.z)).dot(way.normalized()), .04))
    k.push((p + q) / 2, (-tilt, math.degrees(math.atan2(way.x, way.z)), lean))
    fn()
    k.pop()


def pouch(k, w, h, d, mat, flap=.45, snap=True, fine=0):
    """Its back at z = 0, its middle at the origin."""
    k.soft((w, h, d), (0, 0, d / 2), mat, puff=.10, round_=.28, n=5, fine=fine)
    if flap:
        k.soft((w * 1.05, h * flap, d * .34), (0, h * (.5 - flap / 2) + .003, d * .90), mat.shade(.86) if not mat.role else mat, puff=.1, round_=.35, n=4, fine=1)
        if snap:
            k.lathe([(.006, 0), (.0055, .0022), (.003, .0030), (0, .0030)], (0, h * (.5 - flap) + .012, d * 1.06), BLACK, (90, 0, 0), 10, 1)
    for s in (-1, 1):
        k.box((.004, h * .92, .0016), (s * w * .40, -.002, d * 1.005), mat, bevel=0, fine=2)


def radio(k, h=.125, chirp=False):
    """A handheld one, standing, its back at z = 0."""
    k.box((.056, h, .032), (0, 0, .016), BLACK, bevel=.005)
    for i in range(7):
        k.box((.036, .0018, .002), (0, h * .28 - i * .0052, .0325), PLASTIC.of("050506"), bevel=0, fine=1)
    k.box((.030, .015, .002), (0, -h * .18, .0325), PLASTIC.of("39463a"), bevel=0, fine=1)
    for i in range(6):
        k.box((.008, .005, .003), (-.011 + i % 3 * .011, -h * .31 - i // 3 * .009, .0325), PLASTIC.of("2c2d31"), bevel=.001, fine=1)
    k.cyl(.0065, .013, (-.017, h / 2 + .006, .016), BLACK, sides=12, fine=1)
    k.cyl(.0060, .010, (-.002, h / 2 + .005, .016), PLASTIC.of("a8551d"), sides=10, fine=1)
    k.lathe([(.0062, 0), (.0062, .016), (.0045, .020), (.0040, .105), (.0025, .112), (0, .112)], (.017, h / 2, .016), RUBBER, sides=8)


def magazine(k, h=.05, w=.060):
    k.box((w * .40, h, .056 * .4), (0, 0, 0), BLACK, bevel=.003)
    for i in range(3):
        k.box((w * .42, .002, .023), (0, -h * .3 + i * h * .3, 0), PLASTIC.of("26272a"), bevel=0, fine=1)


def buckle(k, w, h, mat=BLACK):
    """The side release kind, facing +z."""
    k.box((w * .46, h, .009), (-w * .26, 0, .0045), mat, bevel=.002)
    k.box((w * .46, h * .84, .008), (w * .25, 0, .004), mat, bevel=.002)
    for s in (-1, 1):
        k.box((w * .30, h * .16, .010), (-w * .02, s * h * .40, .0045), mat, bevel=.0015, fine=1)
    k.box((w * .10, h * 1.12, .006), (w * .50, 0, .004), mat, bevel=.0015, fine=1)


# ----------------------------------------------------------------------------------------------------------------- armor
def plate(k, wide, y0, y1, thick, out, back, mat):
    """A plate in its bag: bowed around the chest, corners cut at the top, round at the edge."""
    nx, ny = ((12, 12), (7, 7), (4, 5))[k.lod]

    def half(t):
        return wide * (1 - .42 * max((t - .70) / .30, 0) ** 1.2 - .06 * max((.08 - t) / .08, 0))

    def skin(top):
        v = []
        for j in range(ny + 1):
            t = j / ny
            for i in range(nx + 1):
                u = i / nx * 2 - 1
                x = u * half(t)
                puff = (1 - abs(u) ** 5) * (1 - abs(2 * t - 1) ** 7)
                p = front(0, y0 + (y1 - y0) * t, out)
                z = p.z - x * x * 1.55 + (thick * (.45 + .55 * puff) if top else 0)
                v.append((x, p.y, z if not back else z))
        return v
    k.push((0, 0, 0), (0, 180, 0) if back else (0, 0, 0))
    a, b = skin(True), skin(False)
    m, w = len(a), nx + 1
    f = [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(ny) for i in range(nx)]
    f += [tuple(m + q for q in reversed(x)) for x in f]
    rim = [i for i in range(nx)] + [j * w + nx for j in range(ny)] + [ny * w + nx - i for i in range(nx)] + [(ny - j) * w for j in range(ny)]
    f += [(rim[i], m + rim[i], m + rim[(i + 1) % len(rim)], rim[(i + 1) % len(rim)]) for i in range(len(rim))]
    k.add(a + b, f, mat, angle=55, closed=True)

    def at(x, t):
        y = y0 + (y1 - y0) * t
        return Vector((x, y, front(0, y, out).z - x * x * 1.55 + thick))
    rows = 6 if not back else 9                       # webbing, sewn down every inch and a half
    for r in range(rows):
        t = .10 + r * (.60 if not back else .70) / (rows - 1)
        h = half(t) * .90
        strap(k, [at(-h + 2 * h * i / 10, t) for i in range(11)], .021, .0022, mat, lambda p: (p.x * 3.1, 0, 1), fine=2)
        for i in range(7):
            x = -h * .92 + h * 1.84 * i / 6
            k.box((.0026, .021, .0022), at(x, t) + Vector((0, 0, .0018)), mat, (0, math.degrees(math.atan(3.1 * x)), 0), 0, 1)
    k.pop()
    return at


@gear("carrier", "chest", 2)
def carrier(k, n):
    out, thick = .010, .034
    at = plate(k, .137, 1.085, 1.425, thick, out, False, WEB)
    rear = plate(k, .140, 1.085, 1.435, thick, out, True, WEB)
    for s in (-1, 1):
        # Over the shoulder: a pad with the strap on it, and its buckle in front.
        way = [(s * .078, 1.392, front(0, 1.39, out).z + .016), (s * .086, 1.445, .118), (s * .092, 1.492, .074), (s * .094, 1.512, .022), (s * .093, 1.508, -.036), (s * .088, 1.478, -.092), (s * .080, 1.425, -.128), (s * .076, 1.395, -.150)]
        path = [Vector(p) for p in sm(way, 3)]
        up = lambda p: (0, .55 + 6 * max(p.y - 1.44, 0), p.z * 6)
        strap(k, path, .052, .013, WEB, up)
        strap(k, [p + Vector((0, .010, .004 if p.z > 0 else -.004)) for p in path[1:-1]], .027, .006, WEB, up, fine=2)
        k.push((s * .083, 1.425, .146), (-34, s * 6, 0))
        buckle(k, .036, .030)
        k.pop()
        # Around the side: two layers, webbing in three rows, a side release at the front.
        a0, a1 = s * 52, s * 128
        shell(k, [[1.105, .1845, .134, 0], [1.112, .1880, .137, 0], [1.150, .1890, .138, 0], [1.205, .1960, .142, -.002], [1.212, .1930, .139, -.002]], WEB, min(a0, a1), max(a0, a1), n=44, thick=.008, soft=2)
        for y in (1.128, 1.158, 1.188):
            strap(k, band(y, s * 57, s * 123, .016), .020, .0022, WEB, fine=1)
        at_body(k, 1.158, s * 47, lambda: buckle(k, .040, .030), .040)
    # In front: three pouches with what goes in a rifle, straps over them.
    for i, x in enumerate((-.082, 0, .082)):
        p = at(x, .20)
        k.push(p, (0, math.degrees(math.atan(3.1 * x)), 0))
        k.soft((.076, .118, .030), (0, 0, .015), WEB, puff=.10, round_=.25, n=6)
        if n == 0 or i:
            k.push((0, .070, .015), (0, 90, 0))
            magazine(k, .050, .058)
            k.pop()
        k.box((.080, .012, .005), (0, .048, .031), WEB, bevel=.0015, fine=1)
        strap(k, [(0, -.055, .031), (0, 0, .0345), (0, .050, .032), (0, .100, .018), (0, .098, .006)], .018, .0025, WEB, lambda p: (0, .4 + p.y * 8, 1), fine=1)
        k.box((.022, .016, .004), (0, .030, .035), NYLON, bevel=.001, fine=1)
        for q in range(4):
            k.tube([(-.034 + q * .0225, -.056, .029), (-.034 + q * .0225, .05, .032)], .0007, NYLON, 3, fine=1)
        k.pop()
    # Above: a pouch for papers with a zip, or the radio and a light.
    p = at(0, .66)
    if n == 0:
        k.soft((.128, .062, .020), p + Vector((0, 0, .006)), WEB, puff=.14, round_=.3, n=6)
        k.tube([p + Vector((-.058, .022, .015)), p + Vector((0, .023, .0185)), p + Vector((.058, .022, .015))], .0024, BLACK, 5, fine=1)
        k.box((.004, .014, .003), p + Vector((.054, .013, .017)), STEEL, bevel=.001, fine=1)
        k.box((.070, .026, .0025), p + Vector((-.010, -.008, .0172)), NYLON, bevel=.001, fine=1)            # where a patch goes
        k.cut([(a, b) for a, b in ci(0, 0, .010, n=6)], .002, p + Vector((-.010, -.008, .0190)), FABRIC.of("8d8f86"), fine=1)
    else:
        k.box((.090, .034, .004), p + Vector((.012, .012, .004)), NYLON, bevel=.001, fine=1)
        k.cyl(.0095, .090, p + Vector((.015, -.018, .010)), BLACK, (0, 0, 90), 14)
        k.cyl(.0125, .020, p + Vector((.066, -.018, .010)), BLACK, (0, 0, 90), 14, fine=1)
        k.push(at(-.085, .56), (0, -15, 0))
        radio(k, .105)
        strap(k, [(-.030, -.012, .001), (-.029, -.012, .034), (.029, -.012, .034), (.030, -.012, .001)], .026, .002, WEB, lambda q: (q.x * 20, 0, 1), fine=1)
        k.pop()
        coil = [Vector((-.085, 1.36, .19)) + Vector((t * .10 + S(t * 75) * .005, t * .09 - t * t * .02, -.03 * t + C(t * 75) * .005)) for t in [i / 90 for i in range(91)]]
        k.tube(coil, .0017, BLACK, 4, fine=1)
    # Behind: the handle to drag them by, a bottle, a tourniquet.
    k.push((0, 0, 0), (0, 180, 0))
    strap(k, sm([(-.045, 1.418, .164), (-.034, 1.452, .176), (.034, 1.452, .176), (.045, 1.418, .164)], 4), .022, .007, WEB, lambda q: (0, .2, 1))
    p = rear(.055, .28)
    k.push(p, (0, 10, 0))
    k.soft((.090, .150, .052), (0, 0, .026), WEB, puff=.16, round_=.36, n=6)
    k.tube(sm([(-.040, .050, .040), (0, .054, .054), (.040, .050, .040)], 4), .0022, BLACK, 5, fine=1)
    k.pop()
    p = rear(-.060, .24)
    k.push(p, (0, -11, 90))
    for i in range(3):
        k.box((.115, .012, .016), (0, (i - 1) * .011, .010), FABRIC.of("23252a"), bevel=.004, fine=1)
    k.cyl(.0045, .100, (0, 0, .022), PLASTIC.of("b5462a"), (0, 0, 90), 8, fine=1)
    k.pop()
    k.pop()


# ---------------------------------------------------------------------------------------------------------------- the neck
def ribbed(k, rows, mat, ribs, deep):
    shell(k, rows, mat, n=64, soft=4, bump=lambda a, y: deep * (S(R(a * 3 + y * 900)) * .6 + S(R(a * ribs)) * .4), angle=70)


@gear("scarf", "chest", 4)
def scarf(k, n):
    """Looks: two ends in front, pulled through a loop, thrown over the shoulder, a thick one all the way round."""
    stripe = WOOL.shade(.45)
    rings = [[1.462, .098, .100, .004], [1.480, .112, .114, .004], [1.505, .112, .116, .004], [1.525, .104, .108, .004], [1.545, .100, .104, .004], [1.560, .090, .094, .006], [1.558, .068, .072, .008]]
    if n == 3:
        rings = [[1.442, .100, .110, -.004], [1.462, .128, .138, -.006], [1.490, .130, .142, -.004], [1.512, .112, .120, 0], [1.532, .116, .124, 0], [1.556, .104, .108, .004], [1.568, .086, .090, .006], [1.560, .066, .070, .008]]
    ribbed(k, rings, WOOL, 14, .0030)
    path = [(.100 * S(R(a)), 1.500 + .018 * S(R(a - 60)), .108 * C(R(a)) - .004) for a in range(-150, 151, 15)]
    strap(k, path, .034, .012, WOOL, fine=1)             # the turn on top of the other, askew
    ends = {0: [(.040, 1.20), (-.032, 1.27)], 1: [(-.030, 1.23), (.024, 1.25)], 2: [(.044, 1.24)], 3: []}[n]

    def tail(x, low, back=False):
        many = 14
        pts = [front(x * (1 + .25 * i / many), 1.485 - (1.485 - low) * i / many, .012, back) for i in range(many + 1)]
        strap(k, pts, .074, .013, WOOL, lambda p: (p.x * 2, .1, -1 if back else 1))
        for i in range(3):
            y = low + .022 + i * .022
            strap(k, [front(x * 1.25, y, .0128, back) + Vector((dx, 0, 0)) for dx in (-.030, .030)], .010, .0135, stripe, lambda p: (p.x * 2, .1, -1 if back else 1), fine=2)
        for i in range(11):
            p = front(x * 1.25 - .034 + i * .0068, low + .003, .018, back)
            k.tube([p, p + Vector((k.r.uniform(-.003, .003), -.018, .002)), p + Vector((k.r.uniform(-.005, .005), -.034, 0))], .0017, WOOL, 4, fine=1)
    for x, low in ends:
        tail(x, low)
    if n == 1:
        k.soft((.085, .060, .050), (0, 1.462, .125), WOOL, puff=.3, round_=.45, n=7)
    if n == 2:
        tail(-.060, 1.22, True)
        strap(k, [Vector(p) for p in sm([(.03, 1.500, .112), (-.050, 1.512, .080), (-.075, 1.524, .010), (-.065, 1.500, -.090), (-.060, 1.470, -.112)], 4)], .072, .014, WOOL, lambda p: (p.x, .08, p.z))


@gear("chain", "chest", 3)
def chain(k, n):
    """Looks: thick flat links, a thin one with a coin, a rope with a small anchor."""
    low = (1.418, 1.372, 1.392)[n]
    pts, m = [], 72
    for i in range(m * 6):
        a = 360 * i / m / 6
        f = max(C(R(a)), 0) ** 1.6
        y = 1.512 - (1.512 - low) * f
        x = S(R(a)) * (.086 if C(R(a)) < 0 else .086 - .010 * f)
        p = front(x, min(y, 1.505), .003, C(R(a)) < 0)
        pts.append(Vector((x, y, p.z)))
    way = [0.0]                                        # as far from one link to the next all the way round
    for i in range(1, len(pts) + 1):
        way.append(way[-1] + (pts[i % len(pts)] - pts[i - 1]).length)
    m = int(way[-1] / .0078) if n == 0 else m
    out, i = [], 0
    for q in range(m):
        while way[i + 1] < way[-1] * q / m:
            i += 1
        out.append(pts[i].lerp(pts[(i + 1) % len(pts)], (way[-1] * q / m - way[i]) / max(way[i + 1] - way[i], 1e-9)))
    pts = out
    if n == 0:
        for i in range(m):
            p, d = pts[i], (pts[(i + 1) % m] - pts[i - 1])
            yaw, pitch = math.degrees(math.atan2(-d.z, d.x)), math.degrees(math.asin(max(min(d.y / max(d.length, 1e-6), 1), -1)))
            if k.lod:
                continue
            k.push(p, (0, yaw, pitch))
            k.tube([(C(R(t)) * .0056, S(R(t)) * .0036, S(R(t * 2)) * .0008) for t in range(0, 360, 60)], .0012, PAINTED, 4, close=True)
            k.pop()
        if k.lod:
            strap(k, pts, .009, .0025, PAINTED, close=True)
    else:
        r = .0011 if n == 1 else .0022
        if n == 2 and k.lod == 0:
            for s in (0, 180):
                k.tube([pts[i // 4].lerp(pts[(i // 4 + 1) % m], i % 4 / 4) + Vector((S(R(i * 80 + s)) * .0012, C(R(i * 80 + s)) * .0012, C(R(i * 80 + s)) * .0008)) for i in range(m * 4)], .0014, PAINTED, 4, close=True)
        else:
            k.tube(pts, r, PAINTED, 5, close=True)
        k.push(pts[0] + Vector((0, -.004, .002)))
        k.tube(k.arc(.0035, 0, 360, 10)[:-1], .0008, PAINTED, 4, close=True, fine=1)
        if n == 1:
            k.lathe([(.0125, -.001), (.0130, 0), (.0125, .001), (.0110, .0012), (.0105, .0006), (0, .0006)], (0, -.017, 0), PAINTED, (90, 0, 0), 22)
            k.cut([(x * .45, y * .45) for x, y in ci(0, 0, .016, n=6)], .0014, (0, -.017, .001), PAINTED.shade(.6), fine=1)
        else:
            k.tube([(0, -.004, 0), (0, -.032, 0)], .0016, PAINTED, 6)
            k.tube([(-.007, -.010, 0), (.007, -.010, 0)], .0013, PAINTED, 5, fine=1)
            k.tube(sm([(-.012, -.022, 0), (-.008, -.030, 0), (0, -.033, 0), (.008, -.030, 0), (.012, -.022, 0)], 3), .0016, PAINTED, 5)
        k.pop()


@gear("tie_in", "chest", 3)
def tie_in(k, n):
    """What a blazer leaves open of it: the opening of src/view/person_mesh.gd, _front()."""
    tie(k, n, True)


@gear("tie", "chest", 4)
def tie(k, n, inside=False):
    """Looks: plain, stripes, dots, a bow tie."""
    dark, light = FABRIC.of("a8a8a8", role="a"), FABRIC.of("c9b98a")
    if n == 3:
        for s in (-1, 1):
            k.push((s * .026, 1.496, .096), (0, s * 14, s * 4))
            k.soft((.046, .034, .013), (0, 0, 0), WEB, puff=.2, round_=.4, n=6)
            for i in (-1, 1):
                k.tube([(-s * .020, i * .003, .006), (s * .012, i * .008, .008)], .0012, dark, 4, fine=1)
            k.pop()
        k.soft((.014, .020, .016), (0, 1.496, .100), dark, puff=.2, round_=.4, n=4)
        return
    for s in (-1, 1):                                  # what of it shows under the collar
        strap(k, [Vector(p) for p in sm([(s * .006, 1.494, .093), (s * .040, 1.510, .072), (s * .074, 1.520, .010)], 4)], .014, .003, WEB, lambda p: (p.x, .3, p.z + .01))
    k.cut([(-.017, .017), (.017, .017), (.011, -.017), (-.011, -.017)], .014, (0, 1.488, .098), WEB, (14, 0, 0), .003)
    rows = [(1.474, .010), (1.40, .019), (1.28, .027), (1.14, .035), (1.055, .042), (1.012, .002)]

    def half(y):
        for (a, p), (b, q) in zip(rows, rows[1:]):
            if b <= y <= a:
                w = p + (q - p) * (a - y) / (a - b)
                return w if not inside else min(w, .001 + .058 * max(y - 1.115, 0) / .345)
        return .002
    low = 1.012 if not inside else 1.125
    ys = [1.474 - i * (1.474 - low) / 22 for i in range(23)][::(1, 2, 3)[k.lod]]
    v, f = [], []
    for y in ys:
        for x, z in ((-1, .003), (-.5, .0062), (0, .0072), (.5, .0062), (1, .003)):
            v.append(front(x * half(y), y, z + .002))
    for r in range(len(ys) - 1):
        for c in range(4):
            f.append((r * 5 + c, (r + 1) * 5 + c, (r + 1) * 5 + c + 1, r * 5 + c + 1))
    k.add(v, f, WEB, angle=60)
    k.add([Vector(p) - Vector((0, 0, .0016)) for p in v], [q[::-1] for q in f], dark, angle=60)
    if n == 1:
        for i in range(11):
            y = 1.445 - i * .038
            if y < low + .03:
                break
            a, b = half(y + .012) * .97, half(y - .012) * .97
            strap(k, [front(-a + (a + b) * j / 4, y + .012 - .024 * j / 4, .0094 - abs(j - 2) * .0009) for j in range(5)], .007, .0008, light, lambda p: (0, 0, 1), fine=2)
    if n == 2:
        for i in range(17):
            y = 1.452 - i * .024
            if y < low + .02:
                break
            h = half(y)
            for x in ([0] if i % 2 else [-.55, .55]) if h < .026 else ([-.42, .42] if i % 2 else [-.78, 0, .78]):
                k.cyl(.0022, .001, front(x * h, y, .0096 - abs(x) * .0022), light, (90, 0, 0), 6, 0, 1)
    if not inside:
        k.box((.044, .0052, .003), front(0, 1.255, .0112), SILVER, bevel=.001, fine=1)


@gear("lanyard", "chest", 2)
def lanyard(k, n):
    low = 1.205
    for s in (-1, 1):
        pts = [Vector(p) for p in sm([(s * .004, low + .030, .0), (s * .028, 1.33, 0), (s * .055, 1.44, 0), (s * .072, 1.498, 0)], 5)]
        pts = [front(p.x, p.y, .003) for p in pts] + [Vector((s * .078, 1.520, .010)), Vector((s * .060, 1.526, -.050)), Vector((0, 1.524, -.074))]
        strap(k, pts, .011, .0014, WEB, lambda p: (p.x * .4, .2, 1) if p.z > .03 else (p.x, .2, p.z), stitch=None)
    k.push(front(0, low, .006))
    k.box((.010, .020, .004), (0, .022, 0), STEEL, bevel=.001)
    k.tube(k.arc(.005, 0, 360, 8, at=(0, .010, 0))[:-1], .001, STEEL, 4, close=True, fine=1)
    k.box((.060, .092, .0030), (0, -.044, 0), PLASTIC.of("d9dcdf"), bevel=.001)
    if n == 0:
        k.pane(.055, .086, (0, -.045, .0018), "id_press", crop=(0, 0, 1, 1))
    else:
        k.box((.054, .020, .001), (0, -.012, .0016), WEB, bevel=0, fine=1)
        k.box((.026, .030, .001), (0, -.042, .0016), PLASTIC.of("9fb2bf"), bevel=0, fine=1)
        k.ball(.0065, (0, -.038, .0020), PLASTIC.of("6d5a4c"), 8, 1, (1, 1, .12))
        k.box((.018, .008, .0008), (0, -.052, .0022), PLASTIC.of("384754"), bevel=0, fine=1)
        for i in range(3):
            k.box((.040 - i * .008, .0028, .0008), (0, -.066 - i * .007, .0017), BLACK, bevel=0, fine=1)
    k.box((.014, .003, .0036), (0, -.004, 0), PLASTIC.of("6b6f73"), bevel=0, fine=1)
    k.pop()


@gear("stethoscope", "chest", 1)
def stethoscope(k, n):
    tube = RUBBER.of("ffffff", role="a")
    neck = sm([(-.064, 1.405, .122), (-.084, 1.470, .090), (-.086, 1.522, .010), (-.052, 1.530, -.060), (0, 1.528, -.078), (.052, 1.530, -.060), (.086, 1.522, .010), (.082, 1.470, .090), (.060, 1.390, .130)], 5)
    k.tube(neck, .0052, tube, 8)
    k.tube(sm([(.060, 1.390, .130), (.050, 1.320, .142), (.046, 1.265, .146), (.050, 1.235, .147)], 5), .0048, tube, 8)
    for x in (-1, 1):                                  # the ear pieces hang on the other end
        k.tube(sm([(-.064, 1.405, .122), (-.064 + x * .012, 1.372, .133), (-.064 + x * .022, 1.318, .142), (-.064 + x * .012, 1.286, .148)], 5), .0026, SILVER, 6)
        k.ball(.0062, (-.064 + x * .011, 1.281, .149), RUBBER, 10, 0, (1, .8, 1))
    k.push((.050, 1.215, .152))
    k.cyl(.0055, .016, (0, .016, 0), SILVER, sides=10, fine=1)
    k.lathe([(.0215, -.004), (.0225, -.001), (.0215, .002), (.013, .005), (.012, .010), (.0145, .012), (.0135, .014), (0, .013)], (0, 0, 0), SILVER, (90, 0, 0), 24)
    k.cyl(.0195, .001, (0, 0, -.0045), PLASTIC.of("d8dadb"), (90, 0, 0), 20, 0, 1)
    k.pop()


@gear("headphones", "chest", 1)
def headphones(k, n):
    """Around the neck."""
    arch = [(.090 * S(R(a)), 1.516 + .012 * C(R(a)), .086 * C(R(a)) - .010) for a in range(110, 251, 10)]
    strap(k, arch, .026, .007, PAINT.of("ffffff", role="a"), lambda p: (p.x, .5, p.z))
    strap(k, [Vector(p) - Vector((p[0] * .06, .002, p[2] * .06)) for p in arch[3:-3]], .022, .008, DARK, lambda p: (-p.x, .2, -p.z), fine=1)
    for s in (-1, 1):
        k.tube(sm([(s * .085, 1.513, -.038), (s * .092, 1.508, -.008), (s * .086, 1.492, .030)], 4), .0045, SILVER, 6)
        k.push((s * .066, 1.478, .070), (28, s * 40, s * 14))
        k.lathe([(.029, -.004), (.033, 0), (.033, .012), (.029, .016), (.018, .018), (0, .018)], (0, 0, 0), PAINT.of("ffffff", role="a"), (90, 0, 0), 26)
        k.lathe([(.020, -.016), (.030, -.015), (.034, -.008), (.032, -.002), (.026, 0)], (0, 0, 0), DARK, (90, 0, 0), 24, 0, 70)
        k.cyl(.020, .002, (0, 0, -.011), FABRIC.of("0c0c0e"), (90, 0, 0), 18, 0, 1)
        k.cyl(.012, .002, (0, 0, .0185), SILVER, (90, 0, 0), 18, .0006, 1)
        k.pop()
    k.tube(sm([(.074, 1.452, .096), (.066, 1.38, .136), (.050, 1.28, .143), (.075, 1.16, .128), (.110, 1.05, .118)], 6), .0016, BLACK, 5, fine=1)


# --------------------------------------------------------------------------------------------------------------- uniforms
def star(points, r0, r1, turn=90):
    return [((r0 if i % 2 == 0 else r1) * C(R(turn + 180 * i / points)), (r0 if i % 2 == 0 else r1) * S(R(turn + 180 * i / points))) for i in range(points * 2)]


@gear("uniform", "chest", 4)
def uniform(k, n):
    """Badge, name, microphone, camera: city, county, state, coastal (src/clothing/outfit.gd, UNIFORMS)."""
    metal = (BRASS, BRASS, SILVER, SILVER)[n]

    def badge():
        if n == 0:                                     # a shield
            o = sm([(0, .033), (.012, .028), (.024, .030), (.026, .012), (.022, -.012), (0, -.033)], 4) + sm([(0, -.033), (-.022, -.012), (-.026, .012), (-.024, .030), (-.012, .028), (0, .033)], 4)[1:-1]
        elif n == 1:
            o = star(6, .034, .019)
        elif n == 2:
            o = star(5, .036, .015)
        else:
            o = sm([(0, .030), (.022, .022), (.030, 0), (.022, -.022), (0, -.030), (-.022, -.022), (-.030, 0), (-.022, .022)], 4, True)
        k.cut(o, .004, (0, 0, .004), metal, bevel=.0012)
        if n in (1, 2):
            for i in range(6 if n == 1 else 5):
                a = R(90 + i * 360 / (6 if n == 1 else 5))
                k.ball(.0028, (C(a) * (.034 if n == 1 else .036), S(a) * (.034 if n == 1 else .036), .005), metal, 8, 1)
        k.lathe([(.0135, 0), (.0135, .0016), (.0115, .0022), (.0110, .0014), (0, .0014)], (0, 0, .006), metal, (90, 0, 0), 24, 1)
        k.cyl(.0105, .0006, (0, 0, .0078), PAINT.of(("23365f", "4a2f1b", "28343f", "7a2411")[n]), (90, 0, 0), 20, 0, 1)
        k.cut(star(5, .0070, .0030), .0012, (0, 0, .0084), metal, fine=1)
        for y in (.0195, -.0190):
            k.box((.026, .0052, .0014), (0, y, .0066), PAINT.of("1c2436"), bevel=0, fine=1)
            for i in range(6):
                k.box((.0020, .0030, .0008), (-.0095 + i * .0038, y, .0076), metal, bevel=0, fine=1)
    at_body(k, 1.345, 34, badge, .002)
    # Their name over the other pocket, and the pockets.
    at_body(k, 1.352, -32, lambda: (k.box((.056, .012, .003), (0, 0, .003), metal, bevel=.0008), [k.box((.0036, .0055, .0008), (-.018 + i * .0060, 0, .0048), BLACK, bevel=0, fine=1) for i in range(7)]), .002)
    for s in (-1, 1):
        def pocket():
            cloth = WEB
            k.soft((.082, .086, .008), (0, -.014, .001), cloth, puff=.12, round_=.4, n=4, fine=2)
            k.cut([(-.043, .018), (.043, .018), (.043, -.002), (0, -.014), (-.043, -.002)], .004, (0, .014, .006), cloth, bevel=.001, fine=2)
            k.cyl(.0048, .002, (0, .007, .009), metal, (90, 0, 0), 12, .0005, 1)
        at_body(k, 1.302, s * 33, pocket, .001)
    # The microphone at the shoulder, with its cord down to the radio.
    k.push((-.118, 1.448, .078), (-38, -28, 0))
    k.box((.036, .054, .020), (0, 0, .010), BLACK, bevel=.005)
    for i in range(5):
        k.box((.022, .0016, .001), (0, .015 - i * .0045, .0203), PLASTIC.of("050506"), bevel=0, fine=1)
    k.cyl(.0045, .002, (0, -.014, .0202), PLASTIC.of("a83a24"), (90, 0, 0), 10, 0, 1)
    k.box((.006, .022, .012), (-.019, -.002, .010), PLASTIC.of("2a2b2e"), bevel=.002, fine=1)
    k.pop()
    many = 130 if k.lod == 0 else 14
    way = sm([(-.118, 1.425, .098), (-.128, 1.34, .112), (-.135, 1.22, .102), (-.150, 1.10, .078), (-.160, 1.00, .060)], 8)
    cord = []
    for i in range(many + 1):
        t = i / many * (len(way) - 1)
        a, b = Vector(way[int(t)]), Vector(way[min(int(t) + 1, len(way) - 1)])
        p = a.lerp(b, t - int(t))
        cord.append(p + (Vector((S(i * 1.15) * .0052, 0, C(i * 1.15) * .0052)) if k.lod == 0 else Vector()))
    k.tube(cord, .0016 if k.lod == 0 else .0045, BLACK, 4)

    def camera():
        k.box((.050, .072, .020), (0, 0, .012), BLACK, bevel=.005)
        k.cyl(.012, .006, (0, .018, .023), PLASTIC.of("2a2b2f"), (90, 0, 0), 18, .001)
        k.cyl(.0075, .002, (0, .018, .0262), CHROME.of("12161f"), (90, 0, 0), 14, 0, 1)
        k.cyl(.0085, .003, (0, -.012, .0225), PLASTIC.of("35363b"), (90, 0, 0), 16, .001, 1)
        k.ball(.0022, (.016, .029, .022), PLASTIC.of("c02418", glow=1.5), 6, 1)
    at_body(k, 1.235, 0, camera, .002)
    if n == 1 or n == 2:                               # their tie
        strap(k, [front(0, 1.48 - i * .02, .004) for i in range(9)], .030, .004, NYLON, lambda p: (0, 0, 1))
        k.cut([(-.015, .015), (.015, .015), (.010, -.015), (-.010, -.015)], .012, (0, 1.488, .096), NYLON, (14, 0, 0), .003)
    for s in (-1, 1):                                  # shoulder straps and what is pinned to a collar
        strap(k, [Vector(p) for p in sm([(s * .158, 1.468, .012), (s * .125, 1.492, .012), (s * .092, 1.510, .012)], 3)], .034, .005, WEB, lambda p: (p.x * 3, 1, 0), fine=2)
        k.cyl(.0050, .003, (s * .100, 1.512, .012), metal, sides=12, bevel=.0006, fine=1)


# ------------------------------------------------------------------------------------------------------------- at the belt
def belt(k, y, wide, thick, mat, out=.004, clasp=None, fine=0):
    strap(k, band(y, 0, 360, out, 48), wide, thick, mat, close=True, stitch=mat.shade(1.8) if not mat.role else None)


def holster(k, gun, mat, thumb=True):
    """Hangs at the side, the barrel down; its back at z = 0, the gun pointing down and its grip back (-x is front here)."""
    k.push((0, 0, .022))
    k.soft((.050, .135, .036), (0, -.055, 0), mat, puff=.12, round_=.35, n=6)
    k.soft((.074, .060, .034), (.008, .006, 0), mat, puff=.10, round_=.35, n=5)
    if gun:
        k.box((.030, .040, .026), (-.004, .046, 0), CHROME.of("1e1f22"), bevel=.003)
        k.box((.095, .036, .026), (.050, .052, 0), GRIP, (0, 0, -14), .007)
        k.box((.014, .010, .012), (-.012, .069, 0), CHROME.of("1e1f22"), bevel=.001, fine=1)
        for i in range(5):
            k.box((.003, .030, .028), (.040 + i * .010, .050 - i * .0025, 0), PLASTIC.of("0a0a0b"), (0, 0, -14), 0, 1)
    if thumb:
        strap(k, [(-.012, .030, .018), (-.006, .062, .019), (.004, .078, .008), (.004, .078, -.010)], .016, .004, mat, lambda p: (0, p.y * 6 - .2, 1), fine=1)
        k.cyl(.0055, .003, (-.012, .034, .024), SILVER, (90, 0, 0), 10, .0006, 1)
    k.box((.040, .060, .012), (0, .010, -.018), mat, bevel=.003, fine=1)
    k.pop()


def cuffs(k):
    for s in (-1, 1):
        k.tube(k.arc(.030, 40, 400, 20, at=(0, -.004 + s * .003, .012 + s * .006)), .0032, SILVER, 6, close=False)
        k.box((.022, .022, .007), (.0, .028, .012 + s * .006), SILVER, bevel=.002, fine=1)


@gear("duty_belt", "hips", 4)
def duty_belt(k, n):
    """Looks: leather, woven, and both again without the pistol."""
    armed, n = n < 2, n % 2
    m = (DARK, NYLON)[n]
    y = .985
    belt(k, y, .056, .007, m)
    if n == 0:
        for q in range(0, 360, 6):
            if 14 < q < 346:
                at_body(k, y, q, lambda: k.box((.0145, .018, .0014), (0, 0, .0066), m, (0, 0, 45), 0, 1), .004)
    at_body(k, y, 0, lambda: (k.box((.060, .064, .006), (0, 0, .012), BRASS if n == 0 else BLACK, bevel=.002), k.box((.040, .044, .003), (0, 0, .0155), m, bevel=.001, fine=1), k.box((.006, .040, .004), (.008, 0, .017), BRASS if n == 0 else BLACK, bevel=.001, fine=1)))
    at_body(k, y - .004, -92, lambda: holster(k, armed, m), .008)
    for a in (24, 42):                                 # two magazines
        at_body(k, y + .004, a, lambda: (k.push((0, .030, .018)), magazine(k, .062, .066), k.pop(), pouch(k, .038, .092, .030, m, .34)), .008)
    at_body(k, y, 66, lambda: pouch(k, .070, .078, .034, m, .60), .008)        # cuffs in their case

    def torch():
        k.tube(k.arc(.020, 0, 360, 14, "xz", (0, .010, .022))[:-1], .0045, m, 6, close=True)
        k.lathe([(.013, -.120), (.014, -.110), (.014, .025), (.020, .040), (.021, .062), (.018, .064), (0, .062)], (0, 0, .022), CHROME.of("202124"), sides=16)
        k.cyl(.017, .002, (0, .065, .022), CHROME.of("cfd8dc"), sides=16, bevel=0, fine=1)
    at_body(k, y, 92, torch, .008)

    def stick():
        k.tube(k.arc(.020, 0, 360, 12, "xz", (0, .004, .022))[:-1], .0045, m, 6, close=True)
        k.lathe([(.0145, -.150), (.0155, -.145), (.0155, .020), (.0175, .030), (.0165, .078), (.018, .086), (0, .088)], (0, 0, .022), RUBBER, sides=14)
    at_body(k, y, 118, stick, .008)

    def talk():
        k.push((0, .024, .003))
        radio(k, .130)
        k.pop()
        k.soft((.064, .085, .042), (0, -.012, .020), m, puff=.08, round_=.3, n=5)
    at_body(k, y, -138, talk, .008)
    at_body(k, y, 156, lambda: pouch(k, .062, .070, .030, m, .5), .008)          # gloves

    def keys():
        k.cyl(.004, .014, (0, .0, .012), SILVER, sides=8, fine=1)
        k.tube(k.arc(.016, 0, 360, 14, at=(0, -.032, .012))[:-1], .0014, SILVER, 5, close=True)
        for i in range(5):
            k.push((-.010 + i * .005, -.046, .012 + i * .002), (0, 12 * i - 24, -16 + i * 8))
            k.cyl(.008, .002, (0, -.006, 0), (BRASS, SILVER)[i % 2], (90, 0, 0), 10, 0, 1)
            k.box((.006, .030, .002), (0, -.026, 0), (BRASS, SILVER)[i % 2], bevel=0, fine=1)
            k.pop()
    at_body(k, y, -164, keys, .008)
    for a in (12, 54, 80, -40, -66, 136, 176):         # what keeps it on the belt under it
        at_body(k, y, a, lambda: (k.box((.018, .064, .003), (0, 0, .0095), m, bevel=.001, fine=1), k.cyl(.004, .002, (0, .018, .012), SILVER, (90, 0, 0), 8, 0, 1)))


@gear("tool_belt", "hips", 2)
def tool_belt(k, n):
    """Looks: a carpenter's, an electrician's."""
    m = LEATHER.of(("a26a37", "3c3d40")[n])
    y = .975
    belt(k, y, .052, .006, m)
    at_body(k, y, 0, lambda: (k.tube([(-.026, -.030, .012), (.026, -.030, .012), (.026, .030, .012), (-.026, .030, .012)], .0040, STEEL, 6, close=True), k.box((.005, .058, .004), (-.002, 0, .014), STEEL, bevel=.001, fine=1)))
    red, yellow = PLASTIC.of("a5281d"), PLASTIC.of("d79a1c")

    def big():
        pouch(k, .140, .165, .050, m, 0)
        k.soft((.128, .092, .030), (0, -.034, .060), m, puff=.16, round_=.4, n=6)
        for x in (-.062, .062):
            for i in range(9):
                k.cyl(.0028, .002, (x, -.070 + i * .018, .052), BRASS, (90, 0, 0), 6, 0, 1)
        for x, c in ((-.045, red), (-.018, yellow)):   # screwdrivers
            k.lathe([(.0095, 0), (.0105, .010), (.0085, .030), (.0105, .055), (.0095, .074), (.004, .078), (0, .078)], (x, .066, .030), c, sides=8)
            k.cyl(.0032, .040, (x, .055, .030), SILVER, sides=6, fine=1)
        k.push((.030, .092, .030), (0, 0, -9))
        for s in (-1, 1):                              # pliers
            k.tube(sm([(s * .016, .060, 0), (s * .017, .028, 0), (s * .006, 0, 0)], 4), .0062, red if n == 0 else PLASTIC.of("1d4a86"), 7)
        k.pop()
        for i in range(7):                             # nails in the small one
            k.cyl(.0018, .030, (-.045 + i * .014, .016 + k.r.uniform(-.004, .006), .066), STEEL, (k.r.uniform(-12, 12), 0, k.r.uniform(-20, 20)), 5, 0, 1)
        k.box((.050, .009, .015), (.030, .088, .052), RUBBER.of("caa13a"), (0, 0, 90), .003, 1)    # a flat pencil's worth of marker
    at_body(k, y - .070, 74, big, .008)

    def hammer():
        k.tube([(-.022, .010, .008), (-.022, .010, .034), (.022, .010, .034), (.022, .010, .008)], .0042, STEEL, 6)
        k.push((0, .030, .024))
        k.lathe([(.012, -.245), (.014, -.235), (.0125, -.150), (.0095, -.080), (.010, .0), (0, .0)], (0, 0, 0), (RUBBER.of("26272a") if n else WOOD.of("a87446")), sides=12, squash=(1, 1.3))
        k.box((.028, .024, .024), (0, .010, 0), STEEL, bevel=.003)
        k.lathe([(.010, 0), (.010, .018), (.0145, .022), (.0145, .036), (.013, .038), (0, .038)], (-.012, .010, 0), STEEL, (0, 0, 90), 14)
        for s in (-1, 1):
            k.tube(sm([(.012, .014, s * .005), (.036, .012, s * .008), (.056, -.004, s * .010)], 4), [.008, .0075, .007, .0065, .006, .005, .004, .003, .002], STEEL, 6)
        k.pop()
    at_body(k, y, -92, hammer, .008)

    def tape():
        k.box((.066, .062, .036), (0, -.022, .022), yellow, bevel=.010)
        k.cyl(.022, .003, (0, -.020, .041), BLACK, (90, 0, 0), 20, .001, 1)
        k.box((.012, .024, .003), (-.036, -.048, .022), SILVER, bevel=.0005, fine=1)
        k.box((.020, .050, .003), (.0, .010, .003), STEEL, bevel=.001, fine=1)
    at_body(k, y, -48, tape, .008)
    if n == 0:
        at_body(k, y - .040, 32, lambda: (pouch(k, .060, .085, .026, m, 0), [k.box((.0075, .050, .0035), (-.018 + i * .012, .050, .012), RUBBER.of(c), (0, 0, k.r.uniform(-5, 5)), .001, 1) for i, c in enumerate(("c8a23a", "a8322a", "c8a23a", "2f3134"))]), .008)
    else:
        at_body(k, y - .040, 32, lambda: (pouch(k, .064, .110, .036, m, 0), k.box((.056, .090, .030), (0, .030, .020), yellow, bevel=.006), k.box((.040, .026, .002), (0, .054, .0355), PLASTIC.of("7c8a72"), bevel=0, fine=1)), .008)
        for i, c in enumerate(("1b1b1d", "a8241c", "2a5d9a", "d8d8d2")):
            at_body(k, y - .015, 118 + i * 9, lambda: k.tube(k.arc(.028, 0, 360, 16, "zy", (0, -.030, .030))[:-1], .0052, PLASTIC.of(c), 6, close=True, fine=int(i > 1)), .006)
    at_body(k, y, 160, lambda: [k.soft((.034, .115, .012), (x, -.045, .010 + z), LEATHER.of("c09a5c"), (0, 0, t), .15, .5, n=5) for x, z, t in ((-.008, 0, 7), (.010, .010, -8))], .008)      # gloves


@gear("hip_pack", "hips", 1)
def hip_pack(k, n):
    belt(k, .985, .026, .003, NYLON, .005)

    def bag():
        k.soft((.205, .118, .068), (0, -.014, .036), WEB, puff=.24, round_=.5, n=9)
        k.soft((.150, .070, .020), (0, -.028, .070), WEB, puff=.2, round_=.5, n=6)
        k.tube(sm([(-.088, .026, .050), (0, .034, .066), (.088, .026, .050)], 6), .0028, BLACK, 5)
        k.tube(sm([(-.062, .006, .078), (0, .009, .083), (.062, .006, .078)], 6), .0022, BLACK, 5, fine=1)
        for x, y, z in ((.080, .018, .056), (-.055, -.002, .083)):
            k.box((.004, .018, .003), (x, y, z), SILVER, bevel=.001, fine=1)
        k.box((.036, .014, .002), (0, -.036, .0815), NYLON, bevel=.0005, fine=1)
    k.push((0, .985, .130))
    bag()
    k.pop()
    at_body(k, .985, 180, lambda: buckle(k, .050, .032), .008)


# ----------------------------------------------------------------------------------------------------------- on the back
@gear("backpack", "chest", 3)
def backpack(k, n):
    """Looks: a school one, a roll top for rain, a small one of canvas and leather."""
    k.push((0, 0, 0), (0, 180, 0))                     # its front looks back
    top, low = (1.470, 1.460, 1.435)[n], (1.030, 1.010, 1.090)[n]
    high, mid = top - low, (top + low) / 2
    wide, deep = (.300, .285, .270)[n], (.150, .150, .125)[n]
    z = .132 + deep / 2
    k.soft((wide, high, deep), (0, mid, z), WEB, puff=.18, round_=.42, n=11, rough=.002)
    trim = NYLON if n < 2 else LEATHER.of("6b4226")
    face = z + deep / 2 + .010
    if n == 0:
        k.soft((wide * .84, high * .46, .058), (0, low + high * .28, face + .004), WEB, puff=.20, round_=.45, n=8)
        k.soft((wide * .66, high * .20, .030), (0, low + high * .20, face + .036), WEB, puff=.2, round_=.45, n=6, fine=2)
        for r, yy, zz in ((wide * .47, top - .055, z + .020), (wide * .40, low + high * .47, face + .014)):
            arch = [(r * C(R(a)), yy + .045 * S(R(a)), zz + (.030 if zz < face else .014) * S(R(a))) for a in range(-10, 191, 12)]
            k.tube(arch, .0036, BLACK, 5)
            for x in (-.03, .05):
                p = Vector((x, yy + .045, zz + (.034 if zz < face else .018)))
                k.box((.005, .024, .003), p + Vector((0, -.012, .003)), SILVER, bevel=.001, fine=1)
        k.box((.056, .030, .002), (0, low + high * .20, face + .054), trim, bevel=.0005, fine=1)
        k.cut(star(3, .010, .005), .002, (0, low + high * .20, face + .056), SILVER, fine=1)
        k.ball(.016, (.070, low + high * .36, face + .046), KNIT.of("c9693a"), 10, 1)        # a charm on the zip
        k.tube([(.060, low + high * .47, face + .030), (.070, low + high * .39, face + .042)], .0012, NYLON, 4, fine=1)
    elif n == 1:
        k.soft((wide * .98, .070, .080), (0, top + .012, z), WEB, puff=.2, round_=.5, n=7)
        k.cyl(.026, wide * .92, (0, top + .046, z + .010), WEB, (0, 0, 90), 14, .006)
        for x in (-.085, .085):
            strap(k, [Vector(p) for p in sm([(x, top + .070, z - .040), (x, top + .078, z + .014), (x, top + .030, z + .064), (x, top - .06, face - .004), (x, low + high * .55, face + .008)], 4)], .022, .003, trim, lambda p: (0, max(p.y - top, 0) * 20, 1))
            k.push((x, low + high * .66, face + .006))
            buckle(k, .030, .034)
            k.pop()
        k.box((wide * .74, .016, .003), (0, low + high * .30, face + .010), PLASTIC.of("c9ced0", glow=.15), bevel=0, fine=1)      # shines back
        k.soft((wide * .80, high * .30, .024), (0, low + high * .20, face + .004), WEB, puff=.1, round_=.4, n=6, fine=2)
    else:
        k.soft((wide * 1.02, high * .50, .020), (0, top - high * .22, face - .004), WEB, puff=.14, round_=.45, n=7)
        k.soft((wide * 1.02, .026, deep * .92), (0, top + .002, z), WEB, puff=.2, round_=.45, n=6)
        k.soft((wide * .74, high * .36, .036), (0, low + high * .24, face + .002), WEB, puff=.2, round_=.45, n=6)
        for x in (-.070, .070):
            strap(k, [(x, top - high * .30, face + .010), (x, low + high * .44, face + .020), (x, low + high * .24, face + .026)], .022, .004, trim, lambda p: (0, 0, 1))
            k.tube([(x + a * .015, low + high * .36 + b * .013, face + .030) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], .0020, BRASS, 5, close=True)
    for s in (-1, 1):                                  # side pockets: a bottle in one
        k.soft((.034, high * .32, deep * .72), (s * (wide / 2 + .006), low + high * .20, z), WEB, puff=.2, round_=.5, n=5, fine=2)
        if s == 1 and n < 2:
            k.lathe([(.030, 0), (.031, .004), (.031, .125), (.020, .145), (.018, .150), (.020, .152), (.020, .172), (.016, .176), (0, .176)], (s * (wide / 2 + .012), low + high * .10, z), (PLASTIC.of("3f7f95"), STEEL)[n], sides=16)
    strap(k, [Vector(p) for p in sm([(-.040, top - .012, .150), (-.030, top + .024, .150), (.030, top + .024, .150), (.040, top - .012, .150)], 4)], .018, .006, trim, lambda p: (0, 1, .01), fine=2)
    k.pop()
    for s in (-1, 1):                                  # the straps over the shoulders and under the arms
        way = sm([(s * .076, 1.440, -.128), (s * .090, 1.496, -.070), (s * .098, 1.512, .006), (s * .104, 1.482, .070), (s * .112, 1.420, .118), (s * .122, 1.330, .130), (s * .138, 1.235, .112)], 4)
        strap(k, way, .050, .012, WEB if n < 2 else trim, lambda p: (p.x * .3, .25 + 6 * max(p.y - 1.44, 0), p.z * 5))
        strap(k, sm([(s * .138, 1.240, .112), (s * .168, 1.170, .070), (s * .186, 1.110, .0), (s * .170, 1.070, -.080), (s * .130, 1.055, -.150)], 4), .020, .003, trim, lambda p: (p.x, 0, p.z))
        k.push((s * .138, 1.236, .124), (6, s * 48, 0))
        k.box((.036, .026, .007), (0, 0, 0), BLACK, bevel=.002, fine=1)
        k.pop()
    if n == 1:
        strap(k, [front(x / 10, 1.335, .020) for x in (-1.15, -.6, 0, .6, 1.15)], .016, .003, trim, lambda p: (p.x * 2, 0, 1), fine=2)
        k.push(front(0, 1.335, .022))
        buckle(k, .034, .022)
        k.pop()


# ------------------------------------------------------------------------------------------------------------------- shoes
BONES["foot"], BONES["shin"] = .08, .49
SKIN, SUEDE = LEATHER.of("ffffff", role="a"), FABRIC.of("ffffff", role="a")
#       z,    half width, middle (toward the other foot), top
LAST = [[-.091, .010, .000, .085], [-.084, .026, .000, .106], [-.060, .0375, .001, .116], [-.020, .0385, .002, .114], [.012, .0385, .003, .110], [.040, .0400, .005, .092], [.075, .0450, .008, .075],
        [.105, .0480, .010, .063], [.135, .0460, .012, .055], [.158, .0395, .013, .048], [.173, .0280, .012, .039], [.181, .0130, .011, .029]]


def shoes(name, looks):
    """For each look the right one, then the left."""
    def deco(fn):
        @model("gear", name, looks * 2)
        def made(k, n):
            k.floor = False
            k.push((0, -BONES["shin" if name.endswith("shaft") else "foot"], 0), (0, 180, 0))
            k.push((0, 0, 0), (0, 0, 0), (1 if n % 2 == 0 else -1, 1, 1))
            fn(k, n // 2)
            k.pop()
            k.pop()
        return fn
    return deco


class Last:
    """The upper: arches from one edge of the sole to the other, from heel to toe."""
    def __init__(self, sole, wide=1.0, high=1.0, toe=1.0, collar=None, box=.72):
        self.sole, self.wide, self.high, self.toe, self.collar, self.box = sole, wide, high, toe, collar, box

    def row(self, z):
        rows = LAST
        i = 0
        while i < len(rows) - 2 and rows[i + 1][0] < z:
            i += 1
        g = [rows[max(i - 1, 0)], rows[i], rows[i + 1], rows[min(i + 2, len(rows) - 1)]]
        t = min(max((z - g[1][0]) / (g[2][0] - g[1][0]), 0), 1)
        w, c, h = (g[1][e] + (g[2][e] - g[1][e]) * (t if i in (0, len(rows) - 2) else t * t * (3 - 2 * t) * .5 + t * .5) for e in (1, 2, 3))
        if z > .10:
            h *= self.toe
        h = h * self.high if z > 0 or self.collar is None else self.collar
        return w * self.wide, c, max(h, self.sole + .012)

    def at(self, z, a, out=0.0):
        """a = 0 at the inner edge of the sole, 90 on top, 180 at the outer edge."""
        w, c, h = self.row(z)
        x, y = C(R(a)), S(R(a))
        up = self.sole + (h - self.sole) * abs(y) ** self.box
        q = Vector((c + math.copysign(abs(x) ** self.box, x) * w, up, z))
        return q + Vector((x * w / .045, y, .8 * max(z - .13, 0) / .05)).normalized() * out if out else q

    def skin(self, k, mat, z0=-.091, z1=.181, out=0.0, a0=0, a1=180, n=26, m=16, fine=0, thick=False):
        if k.skip(fine):
            return
        n, m = (max(int(q * (1, .55, .32)[k.lod]), 3) for q in (n, m))
        v, f = [], []
        for i in range(n + 1):
            t = i / n
            if z0 < -.09 and z1 > .18:                 # closer together at both ends
                t = .5 - .5 * C(math.pi * t) * (1 - .25 * S(math.pi * t) ** 2)
            z = z0 + (z1 - z0) * t
            for j in range(m + 1):
                e = min(i, n - i, j, m - j) if thick else 1
                v.append(self.at(z, a0 + (a1 - a0) * j / m, out if e else out * .2))
        for i in range(n):
            for j in range(m):
                p = i * (m + 1) + j
                f.append((p, p + m + 1, p + m + 2, p + 1))
        nn = Vector()
        for q in f:
            a, b, c = (v[x] for x in q[:3])
            nn += (b - a).cross(c - a) * (1 if (a + b + c).y / 3 > self.sole else 0)
        if z1 > .18 and a0 == 0 and a1 == 180:         # the tip of the toe
            f.append(tuple(range(n * (m + 1) + m, n * (m + 1) - 1, -1)))
        if z0 < -.09 and a0 == 0 and a1 == 180:
            f.append(tuple(range(m + 1)))
        k.add(v, f if nn.y > 0 else [q[::-1] for q in f], mat, angle=60)

    def seam(self, k, pts, r=.0008, mat=None, out=.0006, fine=1):
        k.tube([self.at(z, a, out) for z, a in pts], r, mat or SKIN.shade(.5), 4, fine=fine)

    def outline(self, out, n=40):
        """The edge of the sole."""
        side = []
        for i in range(n // 2 + 1):
            z = -.091 + .272 * (.5 - .5 * C(math.pi * i / (n // 2)))
            side.append(self.row(z) + (z,))
        r = [(c + w + out, z) for w, c, _, z in side] + [(c - w - out, z) for w, c, _, z in side[::-1]]
        lo, hi = -.091 - out, .181 + out
        return [(x, (z if abs(z + .091) > .002 and abs(z - .181) > .002 else (lo if z < 0 else hi))) for x, z in r]


def sole(k, last, layers, mat):
    """layers: [(height, how far out)] from the ground up."""
    n = (44, 24, 14)[k.lod]
    rings = []
    for y, out in layers:
        lift = lambda z: .010 * max((z - .13) / .05, 0) ** 2 if y < .02 else 0        # the toe is off the ground a little
        rings.append([Vector((x, y + lift(z), z)) for x, z in last.outline(out, n)][::-1])
    k.loft(rings, mat, angle=35)


def laces(k, last, z0, z1, rows, mat, wide=.013, bow=True, holes=None):
    """Crossed from the toe up, ending in a bow."""
    pts = [z1 + (z0 - z1) * i / (rows - 1) for i in range(rows)]
    for i, z in enumerate(pts):
        w = wide * (1 + .25 * i / rows)
        a = math.degrees(math.atan2(w, .026))
        k.tube([last.at(z, 90 + a * s, .0030 + (0 if abs(s) == 1 else .0016)) for s in (-1, -.4, .4, 1)], .0019, mat, 5, fine=2)
        for s in (-1, 1):
            if holes:
                p = last.at(z, 90 + a * s * 1.12, .0014)
                k.cyl(.0030, .0016, p, holes, (0, 0, -s * (a + 14)), 8, 0, 1)
            if i < rows - 1:
                k.tube([last.at(z, 90 + a * s, .0028), last.at((z + pts[i + 1]) / 2, 90, .0052), last.at(pts[i + 1], 90 - a * s, .0028)], .0017, mat, 4, fine=1)
    if bow:
        p = last.at(z0, 90, .006)
        k.ball(.0042, p, mat, 8, 1)
        for s in (-1, 1):
            k.tube([p + Vector(q) for q in sm([(0, 0, 0), (s * .014, .006, .004), (s * .028, .000, .012), (s * .024, -.008, .016), (s * .008, -.001, .008), (0, 0, 0)], 4)], .0016, mat, 4, fine=1)
            k.tube([p + Vector(q) for q in sm([(0, 0, 0), (s * .010, .000, .014), (s * .020, -.012, .026)], 4)], .0015, mat, 4, fine=1)


def collar(k, last, high, r, mat, dark, tilt=.012, z=-.030):
    """The padded edge around the ankle, and it is dark inside."""
    ring = [Vector((.002 + .0385 * S(R(a)), high + tilt * (-C(R(a))) * .8, z + .052 * C(R(a)))) for a in range(0, 360, 20)]
    k.tube(ring, r, mat, 8, close=True)
    k.cut([(p.x, -p.z) for p in ring], .003, (0, high - .002, 0), dark, (-90, 0, 0))


@shoes("sneaker", 3)
def sneaker(k, n):
    """Looks: a flat one of canvas, one for running, a skate shoe."""
    white, rub = RUBBER.of("e4e2da"), RUBBER.of("2a2a2c")
    dark, trim = FABRIC.of("1d1d20"), SUEDE.shade(.55)
    last = Last((.026, .034, .028)[n], (1.0, .98, 1.05)[n], (1.0, 1.04, .98)[n], (1.0, 1.05, 1.0)[n])
    last.skin(k, SUEDE)
    if n == 0:
        sole(k, last, [(.0, -.002), (.004, .001), (.028, .002), (.031, -.001)], white)
        k.tube([(x, .020, z) for x, z in last.outline(.0024)], .0012, PLASTIC.of("a32a26"), 4, close=True, fine=1)
        last.skin(k, white, .138, .181, .0016, thick=True, n=10, m=14)                         # a rubber toe
        last.skin(k, white, -.0915, -.070, .0014, 0, 180, 5, 12, 1)
        for z in range(9):
            last.seam(k, [(.137 - z * .0001, a) for a in range(4, 177, 14)][: 1 + 12 * (z == 0)], .0008) if z == 0 else None
        last.seam(k, [(.108, 26), (.080, 52), (.040, 62), (.020, 64)])
        last.seam(k, [(.108, 154), (.080, 128), (.040, 118), (.020, 116)])
    elif n == 1:
        sole(k, last, [(.0, -.004), (.004, .000), (.010, .003), (.022, .001), (.034, .005), (.040, .001)], white)
        sole(k, last, [(-.0005, -.006), (.0045, .0008), (.006, -.002)], rub)
        for i in range(14):                            # cut into the foam
            a = last.outline(-.0008, 28)[i * 2 + 1]
            if -.08 < a[1] < .13:
                k.box((.008, .007, .012), (a[0], .021, a[1]), SUEDE.shade(.7), bevel=.001, fine=1)
        last.skin(k, trim, .128, .181, .0012, 0, 180, 9, 14, thick=True)
        last.skin(k, trim, -.0915, -.050, .0014, 0, 180, 7, 12, thick=True, fine=2)
        for s in (0, 1):
            for j in range(3):                         # bands from the sole to the laces
                f = lambda a: a if s == 0 else 180 - a
                strap(k, [last.at(.085 - j * .026 - q * .004, f(6 + q * 14), .001) for q in range(5)], .009, .0016, trim, lambda p: p - Vector((.006, .04, p.z)), fine=1)
        k.box((.018, .003, .024), last.at(-.088, 90, .002) + Vector((0, .012, .004)), trim, (70, 0, 0), .001, 1)
    else:
        sole(k, last, [(.0, -.001), (.003, .002), (.030, .003), (.033, -.001)], white)
        k.tube([(x, .012, z) for x, z in last.outline(.0030)], .0010, rub, 4, close=True, fine=1)
        last.skin(k, SKIN.shade(.8), .120, .181, .0014, 0, 180, 10, 14, thick=True)
        last.skin(k, SKIN.shade(.8), -.0915, -.040, .0016, 0, 180, 8, 12, thick=True, fine=2)
        for s in (0, 1):                               # its mark: a wave along the side
            f = lambda a: a if s == 0 else 180 - a
            strap(k, [last.at(.085 - i * .013, f(26 + 12 * S(i * .9)), .0012) for i in range(10)], .008, .0014, white, lambda p: p - Vector((.006, .04, p.z)), fine=1)
    strap(k, [last.at(.102 - i * .012, 90, .0004) for i in range(9)] + [Vector((.004, .128, .012))], .030, .0030, SUEDE.shade(.85), lambda p: (0, 1, .5), fine=2)      # the tongue
    laces(k, last, .022, .096, (6, 6, 5)[n], FABRIC.of("e9e6dc" if n != 1 else "2a2b2e"), holes=STEEL if n == 0 else None)
    collar(k, last, .110, (.0045, .0080, .0085)[n], SUEDE.shade(.8), dark)


@shoes("shoe", 2)
def dress(k, n):
    """Looks: laced with a cap over the toes, a loafer."""
    last = Last(.016, .92, .94, .92, box=.80)
    polish = CHROME.of("ffffff", role="a").shade(.8)
    last.skin(k, SKIN)
    sole(k, last, [(.008, .000), (.009, .0025), (.0155, .003), (.017, .000)], LEATHER.of("191412"))
    k.push((0, 0, 0))
    heel = [(x, z) for x, z in last.outline(.001) if z < -.028]
    k.loft([[Vector((x, y, z)) for x, z in sorted(heel, key=lambda q: math.atan2(q[1] + .05, q[0]))][::-1] for y in (0, .010)], RUBBER, angle=30)
    k.pop()
    k.tube([(x, .0165, z) for x, z in last.outline(.0012)], .0009, LEATHER.of("5d4a38"), 4, close=True, fine=1)
    if n == 0:
        for d in (0, .003):
            last.seam(k, [(.128 - d - .004 * abs(a - 90) / 90, a) for a in range(4, 177, 12)])
        for i in range(11):                            # holes punched along the cap
            k.cyl(.0011, .0006, last.at(.1235, 20 + i * 14, .0004), LEATHER.of("0b0a0a"), sides=5, bevel=0, fine=1)
        for f in (lambda a: a, lambda a: 180 - a):
            last.seam(k, [(.082, f(58)), (.070, f(34)), (.052, f(14)), (.045, f(2))])
            last.seam(k, [(-.030, f(2)), (-.034, f(30)), (-.030, f(60))])
        strap(k, [last.at(.088 - i * .012, 90, .0002) for i in range(7)], .022, .0022, SKIN.shade(.8), lambda p: (0, 1, .5), fine=2)
        laces(k, last, .026, .078, 5, FABRIC.of("141416"), .011)
    else:
        apron = [(.060, 40), (.095, 44), (.125, 54), (.143, 90), (.125, 126), (.095, 136), (.060, 140)]
        k.tube([last.at(z, a, .0010) for z, a in sm(apron, 4)], .0022, SKIN.shade(.8), 5, fine=2)
        for i, (z, a) in enumerate(sm(apron, 4)):
            k.box((.0040, .0012, .0012), last.at(z, a, .0034), SKIN.shade(.45), (0, 40, 0), 0, 1)
        strap(k, [last.at(.062, a, .0008) for a in range(6, 175, 12)], .022, .0026, SKIN, lambda p: (p.x - .008, p.y - .03, 0), fine=2)
        k.box((.018, .002, .006), last.at(.062, 90, .0036), LEATHER.of("0b0a0a"), (24, 0, 0), .0005, 1)
        strap(k, [last.at(.046 - i * .008, 90, .0002) for i in range(4)], .026, .0024, SKIN, lambda p: (0, 1, .4), fine=2)
    collar(k, last, .106, .0026, SKIN.shade(.7), LEATHER.of("2a211b"))


@shoes("boot", 2)
def boot(k, n):
    """Looks: a moccasin toe on a white wedge, a logger's on lugs. The shaft is boot_shaft, on the shin."""
    last = Last(.034 if n == 0 else .038, 1.07, 1.08, 1.18, .128, .66)
    last.skin(k, SKIN)
    if n == 0:
        sole(k, last, [(.0, -.001), (.003, .003), (.030, .004), (.034, .003), (.038, .0)], RUBBER.of("dcd5c4"))
        apron = [(.070, 34), (.105, 40), (.140, 56), (.158, 90), (.140, 124), (.105, 140), (.070, 146)]
        for w in (0, .0040):
            k.tube([last.at(z - w, 90 + (a - 90) * (1 - w * 14), .0012) for z, a in sm(apron, 4)], .0019, SKIN.shade(.75), 5, fine=2 if w == 0 else 1)
    else:
        black = RUBBER.of("1b1b1c")
        sole(k, last, [(.018, .0), (.019, .004), (.033, .005), (.036, .004), (.040, .0)], LEATHER.of("3a2b1f"))
        sole(k, last, [(.012, .002), (.020, .0045), (.021, .0)], black)
        o = last.outline(.0015, 44)
        for i, (x, z) in enumerate(o):                 # lugs, and a heel
            if -.030 < z < .030:
                continue
            k.box((.013, .014, .0085), (x * .88, .007 + .010 * max((z - .13) / .05, 0) ** 2, z * .97), black, (0, 90 if abs(z) < .15 and z > -.085 else 0, 0), .001, int(i % 2))
        k.box((.058, .016, .056), (.001, .009, -.056), black, bevel=.004)
        k.box((.060, .012, .100), (.008, .010, .090), black, bevel=.003)
        for d in (0, .0035):
            last.seam(k, [(.128 - d, a) for a in range(4, 177, 12)], .0009, FABRIC.of("cdb98a"))
    k.tube([(x, last.sole + .005, z) for x, z in last.outline(.0022)], .0010, FABRIC.of("d9c79c"), 4, close=True, fine=1)
    for f in (lambda a: a, lambda a: 180 - a):
        for d in (0, .004):
            last.seam(k, [(.086 + d, f(60)), (.076 + d, f(36)), (.050 + d, f(16)), (.040 + d, f(2))], .0008, FABRIC.of("cdb98a"))
            last.seam(k, [(-.024 + d, f(2)), (-.040 + d, f(26)), (-.034 + d, f(60))], .0008, FABRIC.of("cdb98a"))
    strap(k, [last.at(.098 - i * .012, 90, .0004) for i in range(8)], .032, .0030, SKIN.shade(.8), lambda p: (0, 1, .5), fine=2)
    laces(k, last, .018, .092, 6, FABRIC.of("c9a648" if n == 0 else "26221c"), .014, False, BRASS)


def shaft(rows, y, a, out=0.0):
    p = Vector(spot(rows, y, a, out))
    return p


@shoes("boot_shaft", 2)
def boot_shaft(k, n):
    rows = [[.092, .046, .058, .004], [.125, .0535, .066, .004], [.170, .0580, .0680, .005], [.236, .0635, .0725, .005]]
    shell(k, rows, SKIN, n=30, soft=2, angle=70)
    k.tube([shaft(rows, .236, a, .0) for a in range(0, 360, 18)], .0058, SKIN.shade(.75), 7, close=True)
    k.cut([(.056 * S(R(a)), .064 * C(R(a)) + .005) for a in range(0, 360, 24)], .002, (0, .234, 0), LEATHER.of("201a15"), (-90, 0, 0))
    shell(k, [[r[0], r[1] + .0012, r[2] + .0012, r[3]] for r in rows], SKIN.shade(.82), -17, 17, n=60, soft=2, fine=2)
    mat = FABRIC.of("c9a648" if n == 0 else "26221c")
    for i in range(6):
        y = .112 + i * .022
        for s in (-1, 1):
            p = shaft(rows, y, s * 21, .001)
            k.ball(.0036, p, BRASS, 8, 1)
            if i < 5:
                k.tube([shaft(rows, y, s * 21, .003), shaft(rows, y + .011, 0, .005), shaft(rows, y + .022, -s * 21, .003)], .0019, mat, 4, fine=2 if i % 2 == 0 else 1)
        k.tube([shaft(rows, y, a, .0032) for a in (-21, -8, 8, 21)], .0019, mat, 4, fine=1)
    p = shaft(rows, .224, 0, .008)
    k.ball(.0050, p, mat, 8, 1)
    for s in (-1, 1):
        k.tube([p + Vector(q) for q in sm([(0, 0, 0), (s * .018, .008, .002), (s * .032, -.006, .000), (s * .022, -.016, .002), (0, 0, 0)], 4)], .0018, mat, 4, fine=1)
        k.tube([p + Vector(q) for q in sm([(0, 0, 0), (s * .012, -.020, .004), (s * .016, -.046, .001)], 4)], .0017, mat, 4, fine=1)
        for d in (0, .004):
            k.tube([shaft(rows, y, s * (28 + d * 700), .0005) for y in (.100, .15, .19, .228)], .0008, FABRIC.of("cdb98a"), 4, fine=1)
    k.tube([shaft(rows, y, 180, .001) for y in (.100, .16, .230)], .0022, SKIN.shade(.7), 5, fine=1)
    k.tube(sm([shaft(rows, .218, 172, .003), shaft(rows, .244, 172, .004) + Vector((0, .016, 0)), shaft(rows, .244, 188, .004) + Vector((0, .016, 0)), shaft(rows, .218, 188, .003)], 4), .0026, SKIN.shade(.7), 5, fine=1)


@shoes("tall_boot", 1)
def rain_boot(k, n):
    last = Last(.024, 1.08, 1.10, 1.22, .130, .64)
    gum, white = CHROME.of("ffffff", role="a", wear=.1), RUBBER.of("e0dccf")
    gum = RUBBER.of("ffffff", role="a")
    last.skin(k, gum)
    sole(k, last, [(.0, .000), (.003, .004), (.022, .0045), (.026, .004), (.029, .0)], white)
    for i, (x, z) in enumerate(last.outline(.0050, 60)):
        k.box((.0035, .012, .0035), (x, .012, z), white, bevel=0, fine=1)
    last.skin(k, gum.shade(.9), .128, .181, .0018, 0, 180, 9, 14, thick=True)
    k.tube([last.at(-.030 + i * .008, 90 - 86, .001) for i in range(12)], .0016, gum.shade(.8), 4, fine=1)
    k.tube([(x, .040, z) for x, z in last.outline(.0010)][30:] if False else [last.at(-.088, a, .0012) for a in range(10, 171, 16)], .0020, gum.shade(.8), 5, fine=1)


@shoes("tall_boot_shaft", 1)
def rain_shaft(k, n):
    gum = RUBBER.of("ffffff", role="a")
    rows = [[.092, .048, .060, .004], [.125, .0560, .068, .004], [.200, .0630, .0735, .005], [.300, .0680, .0775, .005], [.366, .0705, .0790, .005]]
    shell(k, rows, gum, n=30, soft=2, angle=70, bump=lambda a, y: .0012 * S(y * 260 + a * .05) * max(1 - abs(y - .125) / .05, 0))
    k.tube([shaft(rows, .364, a) for a in range(0, 360, 18)], .0034, gum.shade(.85), 6, close=True)
    k.tube([shaft(rows, .346, a, .0008) for a in range(0, 360, 18)], .0018, gum.shade(.8), 5, close=True, fine=1)
    k.cut([(.062 * S(R(a)), .070 * C(R(a)) + .005) for a in range(0, 360, 24)], .002, (0, .361, 0), FABRIC.of("26262a"), (-90, 0, 0))
    strap(k, [shaft(rows, .322 + .0 * a, a, .001) for a in range(56, 126, 12)], .014, .0030, gum.shade(.85), fine=1)
    k.box((.004, .018, .016), shaft(rows, .322, 62, .003), STEEL, (0, 0, 0), .001, 1)
