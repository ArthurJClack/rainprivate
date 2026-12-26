"""What people wear on their heads, in the space of the head bone: the middle of the skull at y = .112, half as big as (.084,
.122, .102). Built with the face to +z and turned, so that files look to -z like people do. Role a = the color it comes in.
One look is one variant; helmets with a visor have it down in even looks and up in odd ones. src/view/head_mesh.gd puts them on.
"""
import math

from kit import CHROME, FABRIC, FOAM, GLASS, KNIT, LEATHER, PAINT, PAPER, PLASTIC, RUBBER, STEEL, Mat
from . import model
from .signs import FONT, GOLD, ci, fish, sm

SHELL, WOOL, CLOTH = PAINT.of("ffffff", role="a"), KNIT.of("ffffff", role="a"), FABRIC.of("ffffff", role="a")
BLACK, LINER = PLASTIC.of("0d0d0f"), FABRIC.of("1b1c1f")
SMOKE = Mat("chrome", "14161b")
S, C, R = math.sin, math.cos, math.radians


def wear(name, count=1):
    def deco(fn):
        @model("clothing", name, count)
        def made(k, n):
            k.push((0, 0, 0), (0, 180, 0))
            fn(k, n)
            k.pop()
        return fn
    return deco


def smooth(rows, n):
    out = []
    for i in range(len(rows) - 1):
        g = [rows[max(i - 1, 0)], rows[i], rows[i + 1], rows[min(i + 2, len(rows) - 1)]]
        for q in range(n):
            t = q / n
            out.append([.5 * (2 * g[1][e] + (g[2][e] - g[0][e]) * t + (2 * g[0][e] - 5 * g[1][e] + 4 * g[2][e] - g[3][e]) * t * t + (3 * g[1][e] - g[0][e] - 3 * g[2][e] + g[3][e]) * t ** 3) for e in range(4)])
    return out + [list(rows[-1])]


def spot(rows, y, a, out=0.0):
    """Where a shell is at height y, a degrees from the front."""
    rows = sorted(rows, key=lambda r: r[0])
    for p, q in zip(rows, rows[1:]):
        if p[0] <= y <= q[0]:
            t = (y - p[0]) / max(q[0] - p[0], 1e-6)
            w, d, z = (p[e] + (q[e] - p[e]) * t for e in (1, 2, 3))
            break
    else:
        _, w, d, z = rows[0] if y < rows[0][0] else rows[-1]
    return (S(R(a)) * (w + out), y, C(R(a)) * (d + out) - z)


def shell(k, rows, mat, a0=0, a1=360, n=40, thick=0.0, inside=None, bump=None, fine=0, soft=3, angle=50.0):
    """rows: [height, half width, half depth, how far back] from the bottom up; from a0 to a1 degrees, 0 = in front.
    thick: another skin that far inside, with the edges closed. bump(a, y) -> m outward."""
    if k.skip(fine):
        return
    many = max(int(n * abs(a1 - a0) / 360 * (1, .5, .28)[k.lod]), 3 if a1 - a0 < 359 else 7)
    rr = smooth(rows, max(soft - k.lod, 1)) if soft > 1 else [list(r) for r in rows]
    if k.lod == 2 and len(rr) > 6:
        rr = rr[::2] + ([rr[-1]] if len(rr) % 2 == 0 else [])
    whole = a1 - a0 > 359
    cols = many if whole else many + 1

    def skin(off, m, flip):
        vs, fs = [], []
        for y, w, d, z in rr:
            for c in range(cols):
                a = R(a0 + (a1 - a0) * c / many)
                b = (bump(math.degrees(a), y) if bump else 0) - off
                vs.append((S(a) * max(w + b, .0004), y - (off if y > .2 else 0), C(a) * max(d + b, .0004) - z))
        for r in range(len(rr) - 1):
            for c in range(many):
                e = (c + 1) % cols
                f = (r * cols + c, r * cols + e, (r + 1) * cols + e, (r + 1) * cols + c)
                fs.append(f[::-1] if flip else f)
        k.add(vs, fs, m, angle=angle)
        return vs
    o = skin(0, mat, False)
    if k.lod == 2 and thick:
        skin(.001, inside or mat, True)
        return
    if thick:
        i = skin(thick, inside or mat, True)
        vs, fs, m = o + i, [], len(o)
        last = (len(rr) - 1) * cols
        for c in range(many):
            e = (c + 1) % cols
            fs.append((c, m + c, m + e, e))
            if rr[-1][1] > .01:
                fs.append((last + c, last + e, m + last + e, m + last + c))
        if not whole:
            for r in range(len(rr) - 1):
                p, q = r * cols, (r + 1) * cols
                fs.append((p, q, m + q, m + p))
                p, q = p + many, q + many
                fs.append((p, m + p, m + q, q))
        k.add(vs, fs, mat, angle=20)


def line(k, rows, pts, r, mat, out=0.0, fine=0, close=False, flat=1.0, sides=6):
    """A seam, a strap or a rim that lies on a shell. pts: [(degrees, height), ...]"""
    k.tube([spot(rows, y, a, out) for a, y in pts], r, mat, sides, fine=fine, close=close, flat=flat)


def around(y, a0=0, a1=360, n=36):
    return [(a0 + (a1 - a0) * i / n, y) for i in range(n if a1 - a0 > 359 else n + 1)]


def badge(k, rows, y, a, fn, out=.002):
    """fn draws something flat, facing +z, laid on a shell."""
    p, q = spot(rows, y, a, out), spot(rows, y + .02, a, out)
    tilt = math.degrees(math.atan2(math.hypot(p[0], p[2]) - math.hypot(q[0], q[2]), .02))
    k.push(p, (-tilt, a, 0))
    fn()
    k.pop()


DOME = [[.170, .122, .142, .0], [.215, .104, .124, .002], [.250, .070, .086, .004], [.268, .030, .038, .005], [.272, .001, .001, .005]]


# --------------------------------------------------------------------------------------------------------------- helmets
def full(k, clear, up):
    low = [[-.050, .080, .092, .004], [-.035, .104, .124, -.002], [.010, .118, .148, -.006], [.062, .123, .150, -.002]]
    side = [[.062, .123, .150, -.002], [.115, .125, .146, 0], [.170, .122, .142, 0]]
    top = DOME
    every = low + side[1:] + top[1:]
    shell(k, low, SHELL, thick=.010, inside=LINER)
    shell(k, side, SHELL, 68, 292, thick=.010, inside=LINER)
    shell(k, top, SHELL, thick=.010, inside=LINER)
    shell(k, [[-.056, .076, .088, .004], [-.052, .088, .100, .003], [-.038, .094, .110, .0]], BLACK, soft=2)      # the roll under it
    edge = [(68 - 136 * i / 12, .063) for i in range(13)] + [(-68, .100), (-68, .140)] + [(-68 + 136 * i / 12, .170) for i in range(13)] + [(68, .140), (68, .100)]
    line(k, every, edge, .0042, RUBBER, .0005, close=True)
    for s in (-1, 1):                                  # what the visor turns on
        badge(k, every, .122, s * 82, lambda: (k.cyl(.019, .010, (0, 0, .002), BLACK, (90, 0, 0), 18, .002), k.cyl(.010, .004, (0, 0, .009), STEEL, (90, 0, 0), 12, .001, fine=1)))
        badge(k, every, .205, s * 26, lambda: (k.box((.026, .010, .010), (0, 0, .002), BLACK, bevel=.003, fine=1), k.box((.018, .003, .004), (0, 0, .007), PLASTIC.of("2b2c30"), fine=2)))
        line(k, every, [(s * 34, .176), (s * 50, .205), (s * 90, .226), (s * 140, .215), (s * 172, .176)], .0035, SHELL.shade(.45), .0006, flat=.4)
        line(k, every, [(s * 30, .050), (s * 60, .040), (s * 100, .062), (s * 150, .030)], .0060, SHELL.shade(.45), .0002, flat=.3, fine=1)
        line(k, every, [(s * 100, -.030), (s * 70, -.044)], .006, LEATHER.of("141415"), -.012, fine=1, flat=.3)
    for i in range(3):
        badge(k, every, .008 + i * .010, 0, lambda: k.box((.052 - i * .006, .0050, .006), (0, 0, .0), BLACK, bevel=.0015, fine=1))
    shell(k, [[.196, .1135, .1330, .002], [.204, .1160, .1400, .003], [.212, .1090, .1300, .003]], BLACK, 150, 210, fine=1, soft=2)      # air out at the back
    badge(k, every, .150, 180, lambda: k.text("HALYARD", .013, (0, 0, .0004), PAINT.of("e8e6de"), font=FONT["ital"], depth=.0012, fine=1, res=2))
    badge(k, every, .196, 0, lambda: k.text("HALYARD", .011, (0, 0, .0004), PAINT.of("e8e6de"), font=FONT["ital"], depth=.0012, fine=1, res=2))
    v = GLASS if clear else SMOKE
    if not up:
        rows = [[.058, .1255, .1530, -.002], [.115, .1280, .1500, 0], [.176, .1250, .1450, 0]]
        shell(k, rows, v, -72, 72, thick=0 if clear else .002, inside=v, soft=2)
        line(k, rows, [(-52, .064), (-44, .064)], .004, BLACK, .001, fine=1)
        line(k, rows, [(-72, .060), (-72, .174)], .0015, BLACK, fine=1)
        line(k, rows, [(72, .060), (72, .174)], .0015, BLACK, fine=1)
    else:
        rows = [[.172, .1275, .1490, 0], [.214, .1120, .1350, .002], [.262, .0740, .0960, .004]]
        shell(k, rows, v, -72, 72, thick=0 if clear else .002, inside=v, soft=2)


@wear("full", 2)
def full_(k, n):
    full(k, False, n == 1)


@wear("full_clear", 2)
def full_clear(k, n):
    full(k, True, n == 1)


def lid(k, n):
    side = [[.022, .104, .114, .012], [.040, .110, .122, .010], [.085, .118, .134, .004], [.150, .120, .138, 0]]
    top = [[.150, .120, .138, 0], [.200, .110, .128, .002], [.238, .080, .096, .004], [.262, .036, .044, .005], [.268, .001, .001, .005]]
    every = side + top[1:]
    shell(k, side, SHELL, 74, 286, thick=.012, inside=LEATHER.of("5a3b26") if n == 0 else LINER)
    shell(k, top, SHELL, thick=.012, inside=LEATHER.of("5a3b26") if n == 0 else LINER)
    rim = [(74 - 148 * i / 12, .150) for i in range(13)] + [(-74, .10), (-75, .05), (-80, .023)] + [(-80 - 200 * i / 14, .022) for i in range(1, 14)] + [(80, .023), (75, .05), (74, .10)]
    line(k, every, rim, .0040, CHROME if n == 0 else RUBBER, .0005, close=True)
    for s in (-1, 1):
        k.tube([(s * .102, .045, .018), (s * .088, .005, .030), (s * .060, -.030, .034), (s * .026, -.041, .036), (0, -.044, .037)], .009, LEATHER.of("161617"), 6, flat=.25)
        for a in (30, 0, -30):
            badge(k, every, .166, a, lambda: k.cyl(.0055, .004, (0, 0, .001), CHROME, (90, 0, 0), 10, .001, fine=1))
    if n == 0:                                         # a stripe over the top, a short peak
        for w, m in ((.018, PAINT.of("efe9da")), (.0045, SHELL.shade(.5))):
            for s in (-1, 1) if w < .01 else (0,):
                line(k, every, [(0, y) for y in (.156, .180, .205, .232, .250, .262)], w, m, .0004, flat=.08) if s == 0 else None
        k.loft([[(S(R(a)) * (.122 + t * .012), .152 - t * .010 - abs(S(R(a))) * t * .012, C(R(a)) * (.140 + t * .045)) for a in range(-50, 51, 10)] + [(S(R(a)) * (.122 + t * .012), .149 - t * .010 - abs(S(R(a))) * t * .012, C(R(a)) * (.140 + t * .045)) for a in range(50, -51, -10)] for t in (0, .5, 1)][::-1], BLACK)
    else:                                              # ski: vents and a goggle clip
        for a in (-40, -14, 14, 40):
            for y in (.196, .222):
                badge(k, every, y, a, lambda: k.box((.010, .015, .005), (0, 0, .0), BLACK, bevel=.002, fine=1))
        line(k, every, around(.158, 95, 265, 20), .009, FABRIC.of("202226"), .002, flat=.25)
        badge(k, every, .158, 180, lambda: k.box((.034, .026, .008), (0, 0, .004), BLACK, bevel=.003))
        badge(k, every, .100, 100, lambda: k.text("PEAK 9", .014, (0, 0, .0005), PAINT.of("1d1e21"), font=FONT["fat"], depth=.001, fine=1, res=2))


@wear("open")
def open_(k, n):
    lid(k, 0)


@wear("snow")
def snow(k, n):
    lid(k, 1)


@wear("bike")
def bike(k, n):
    ribs = [0, 22, 48, 84, 122, 156, 180, 204, 238, 276, 312, 338]
    rows = [[.160, .100, .130, .004], [.176, .107, .142, .006], [.206, .098, .136, .010], [.236, .070, .108, .016], [.252, .034, .060, .020]]
    shell(k, [[.150, .098, .128, .003], [.160, .106, .140, .005], [.172, .106, .141, .006]], SHELL, thick=.012, inside=FOAM.of("1c1d1f"), soft=2)
    shell(k, [[.164, .094, .122, .004], [.204, .086, .118, .010], [.232, .060, .092, .016], [.246, .001, .001, .020]], FOAM.of("222327"), soft=2)
    for i, a in enumerate(ribs):
        w = .0135 if i % 2 == 0 else .010
        k.tube([spot(rows, y, a + (y - .16) * (0 if a in (0, 180) else 60 * (1 if a < 180 else -1)), -.003) for y in (.168, .186, .206, .226, .242, .252)], [w, w, w * .95, w * .85, w * .8, w * .8], SHELL if i % 2 == 0 else SHELL.shade(.8), 6, flat=.62, least=4)
    k.ball(.036, (0, .247, -.020), SHELL, 14, squash=(1, .30, 1.6))
    for s in (-1, 1):
        k.tube([(s * .092, .160, .050), (s * .089, .080, .022), (s * .070, .000, .026), (s * .030, -.028, .034), (0, -.031, .036)], .0070, FABRIC.of("17181a"), 5, flat=.2)
        k.tube([(s * .092, .160, -.050), (s * .090, .080, .018)], .0070, FABRIC.of("17181a"), 5, flat=.2)
        k.box((.010, .020, .006), (s * .092, .078, .020), BLACK, bevel=.002, fine=1)
    k.box((.030, .016, .010), (.016, -.031, .038), BLACK, bevel=.003, fine=1)
    k.cyl(.014, .016, (0, .118, -.112), BLACK, (90, 0, 0), 14, .002)
    k.tube([(-.090, .150, -.040), (-.060, .124, -.092), (0, .118, -.106), (.060, .124, -.092), (.090, .150, -.040)], .007, BLACK, 5, flat=.35)


@wear("riot", 2)
def riot(k, n):
    side = [[.012, .108, .118, .012], [.085, .120, .136, .004], [.158, .122, .140, 0]]
    top = [[.158, .122, .140, 0], [.206, .110, .128, .002], [.244, .078, .094, .004], [.264, .034, .042, .005], [.268, .001, .001, .005]]
    every = side + top[1:]
    shell(k, side, SHELL, 72, 288, thick=.010, inside=LINER)
    shell(k, top, SHELL, thick=.010, inside=LINER)
    line(k, every, around(.152, -96, 96, 22), .0085, BLACK, .003, flat=.55)
    shell(k, [[-.045, .092, .104, .020], [-.010, .104, .118, .016], [.020, .110, .122, .012]], LEATHER.of("141517"), 95, 265, thick=.012, soft=2)
    for s in (-1, 1):
        badge(k, every, .152, s * 92, lambda: (k.cyl(.020, .014, (0, 0, .004), BLACK, (90, 0, 0), 8, .003), k.cyl(.009, .006, (0, 0, .013), STEEL, (90, 0, 0), 6, .001, fine=1)))
        k.tube([(s * .108, .030, .010), (s * .080, -.022, .032), (s * .034, -.045, .046), (0, -.046, .050)], .011, FABRIC.of("151618"), 5, flat=.22)
    k.soft((.060, .022, .026), (0, -.040, .056), BLACK, puff=.3, n=5)
    badge(k, every, .200, 0, lambda: (k.box((.050, .020, .003), (0, 0, .001), PAINT.of("d8d8d2"), bevel=.002, fine=1), k.text("RIOT 04", .0095, (0, 0, .003), PAINT.of("16181c"), font=FONT["plain"], depth=.0006, fine=2, res=1)))
    rows = [[-.036, .114, .150, -.010], [.055, .126, .166, -.006], [.156, .129, .154, 0]] if n == 0 else [[.160, .131, .156, 0], [.226, .114, .158, 0], [.300, .086, .146, 0]]
    shell(k, rows, GLASS, -74, 74, soft=2)
    line(k, rows, around(rows[0 if n == 0 else 2][0], -74, 74, 14), .0045, RUBBER, 0, flat=.7)
    line(k, rows, around(rows[2 if n == 0 else 0][0], -74, 74, 14), .0055, BLACK, 0, flat=.7)


# ------------------------------------------------------------------------------------------------------------------ hats
CROWN = [[.160, .0905, .1100, -.004], [.176, .0935, .1130, -.004], [.206, .0900, .1090, -.002], [.236, .0740, .0910, .0], [.258, .0460, .0570, .002], [.268, .0180, .0220, .003], [.270, .001, .001, .003]]


def bill(k, m, wide=62, far=.072, drop=.022, y=.1635, under=None):
    many = (16, 8, 5)[k.lod]
    rows = []
    for t in (0, .35, .7, .93, 1.0):
        row = []
        for i in range(many + 1):
            u = 2 * i / many - 1
            a = R(u * wide)
            w = (1 - abs(u) ** 2.6) ** .5 if abs(u) < 1 else 0
            row.append((S(a) * (.0935 + .004 * t), y - drop * u * u * (.10 + 1.15 * t) - .004 * t, C(a) * .112 + .004 + far * t * w))
        rows.append(row)
    for off, mm, flip in ((0, m, False), (-.0032, under or m, True)):
        vs = [(x, yy + off, z) for row in rows for x, yy, z in row]
        c = many + 1
        fs = [(r * c + i, (r + 1) * c + i, (r + 1) * c + i + 1, r * c + i + 1) for r in range(len(rows) - 1) for i in range(many)]
        k.add(vs, [f[::-1] for f in fs] if flip else fs, mm, angle=60)
    k.tube([(x, yy - .0016, z) for x, yy, z in rows[-1]], .0021, m, 5)
    for t in (1, 2, 3):
        k.tube([(x, yy + .0004, z) for x, yy, z in rows[t]], .0006, m.shade(.6), 4, fine=2)


@wear("cap", 5)
def cap(k, n):
    mesh = n == 3
    shell(k, CROWN, CLOTH, n=44, thick=.003, inside=LINER, bump=lambda a, y: -.0014 * (1 if abs((a + 30) % 60 - 30) < 5 else 0)) if not mesh else (
        shell(k, CROWN, CLOTH, -62, 62, thick=.003, inside=LINER), shell(k, CROWN, FABRIC.of("26282b"), 62, 298, thick=.003, inside=LINER))
    for i in range(6):                                 # the seams between the panels
        line(k, CROWN, [(30 + i * 60, y) for y in (.162, .176, .206, .236, .258, .268)], .0011, CLOTH.shade(.62), .0003, fine=1, sides=4)
        badge(k, CROWN, .232, i * 60, lambda: k.cyl(.0032, .0014, (0, 0, .0002), CLOTH.shade(.55), (90, 0, 0), 8, 0, fine=2))
    k.ball(.0068, (0, .2705, -.003), CLOTH, 10, squash=(1, .55, 1))
    bill(k, CLOTH if n != 4 else FABRIC.of("20242a"))
    line(k, CROWN, around(.163), .0024, CLOTH.shade(.75), .0004, fine=1, close=True, flat=.5)
    # The gap at the back with its strap.
    line(k, CROWN, [(180 + 26 * C(R(t)) * 1.0, .166 + .030 * S(R(t))) for t in range(0, 181, 15)], .0018, CLOTH.shade(.6), .0004, fine=1)
    line(k, CROWN, around(.168, 152, 208, 8), .0060, BLACK, .0016, flat=.22, fine=1)
    if n == 1:
        badge(k, CROWN, .206, 0, lambda: (k.cut(k.rounded(.062, .034, .006), .002, (0, 0, .001), LEATHER.of("8a5c34")), k.text("DEEP COVE", .0088, (0, .004, .0022), Mat("leather", "2c1a0e"), font=FONT["slab"], depth=.0006, fine=1, width=.052, res=1),
                                          k.cut([(x * .018, y * .018 - .008) for x, y in fish(0, 0, 1)], .001, (0, 0, .0025), Mat("leather", "2c1a0e"), fine=1)))
    elif n == 2:
        badge(k, CROWN, .208, 0, lambda: k.text("P H", .026, (0, 0, .0008), PAINT.of("f0ece0"), font=FONT["slab"], depth=.002, res=2))
    elif n == 3:
        badge(k, CROWN, .206, 0, lambda: (k.cut(ci(0, 0, .021, n=20), .002, (0, 0, .001), PAINT.of("d8a531")), k.text("TIMBER", .0072, (0, 0, .0022), PAINT.of("2a2018"), font=FONT["fat"], depth=.0006, fine=1, res=1)))
    elif n == 4:
        badge(k, CROWN, .206, 0, lambda: k.cut(ci(0, 0, .014, 0, 360, 3), .0022, (0, 0, .001), PAINT.of("e8e4d8")))


@wear("beanie", 3)
def beanie(k, n):
    rib = lambda a, y: .0016 * C(R(a * 36))
    crown = [[.168, .0930, .1130, .0], [.200, .0930, .1120, .002], [.236, .0790, .0960, .006], [.262, .0520, .0640, .010], [.277, .0220, .0270, .013], [.280, .001, .001, .014]] if n != 1 else \
            [[.168, .0930, .1130, .0], [.205, .0950, .1150, .006], [.246, .0820, .1000, .020], [.272, .0560, .0660, .036], [.284, .0240, .0280, .046], [.286, .001, .001, .048]]
    shell(k, crown, WOOL, n=72, thick=.003, inside=WOOL.shade(.5), bump=rib if k.lod == 0 else None)
    shell(k, [[.132, .0890, .1080, .002], [.136, .0965, .1160, .002], [.160, .0985, .1185, .002], [.180, .0980, .1180, .001], [.186, .0930, .1130, .001]], WOOL.shade(.92), n=72, bump=(lambda a, y: .0020 * C(R(a * 36))) if k.lod == 0 else None, soft=2)
    if n == 2:
        k.ball(.026, (0, .292, -.014), WOOL.shade(1.3), 12, squash=(1, .9, 1))
        for i in range(26):
            u, v = i * 2.4, 1 - 2 * (i + .5) / 26
            q = (C(u) * (1 - v * v) ** .5, v, S(u) * (1 - v * v) ** .5)
            k.ball(.0075, (q[0] * .024, .292 + q[1] * .022, -.014 + q[2] * .024), WOOL.shade(1.15 + .3 * (i % 2)), 5, fine=1)
    if n != 2:
        badge(k, [[.13, .0985, .1185, .002], [.19, .0985, .1185, .002]], .160, 0 if n == 0 else 32, lambda: (k.box((.030, .018, .002), (0, 0, .001), LEATHER.of("7a4a28") if n == 0 else FABRIC.of("e0ddd0"), bevel=.0006), k.text("TIDEWORN" if n == 0 else "NR", .0052 if n == 0 else .010, (0, 0, .0022), PAINT.of("1f1812"), font=FONT["slab"], depth=.0004, fine=1, res=1)))


@wear("bucket", 2)
def bucket(k, n):
    crown = [[.166, .0930, .1120, 0], [.200, .0905, .1090, 0], [.246, .0820, .0990, .001], [.252, .0760, .0930, .001], [.254, .040, .048, .001], [.2545, .001, .001, .001]]
    shell(k, crown, CLOTH, n=40, thick=.003, inside=LINER, soft=2)
    brim = [[.118, .1390, .1600, 0], [.134, .1230, .1430, 0], [.150, .1080, .1270, 0], [.168, .0935, .1125, 0]]
    shell(k, brim, CLOTH, n=40, thick=.003, inside=CLOTH.shade(.7), soft=2, bump=lambda a, y: .004 * C(R(a * 3 + 40)) * max(0, (.150 - y) / .03))
    for i in range(6):
        y = .122 + i * .008
        line(k, brim, around(y), .0007, CLOTH.shade(.62), .0004, fine=2, close=True, sides=4)
    line(k, crown, around(.248), .0012, CLOTH.shade(.62), .0003, fine=1, close=True)
    for a in (90, 270):
        for d in (-8, 8):
            badge(k, crown, .215, a + d, lambda: k.cyl(.0040, .0016, (0, 0, .0004), STEEL, (90, 0, 0), 10, .0004, fine=1))
    if n == 1:                                         # flies in the band
        line(k, crown, around(.182), .0095, FABRIC.of("cfc6a8"), .0014, close=True, flat=.16)
        for i, (a, c) in enumerate(((38, "d2542e"), (62, "e0c23c"), (-44, "3f8fae"), (-70, "7ab04a"), (110, "c23d6c"))):
            badge(k, crown, .184, a, lambda: (k.tube([(-.006, 0, .004), (.004, .001, .005), (.008, .005, .005), (.004, .008, .005)], .0007, STEEL, 4, fine=1), k.ball(.0045, (-.002, .002, .005), Mat("paint", c), 6, squash=(1.6, .8, .8), fine=0 if i < 2 else 1)))


@wear("brim", 3)
def felt(k, n):
    m = CLOTH
    crown = [[.166, .0925, .1130, 0], [.200, .0895, .1090, 0], [.240, .0800, .1000, 0], [.272, .0660, .0880, .002], [.281, .0520, .0740, .003], [.276, .0300, .0560, .004], [.266, .0080, .0340, .004], [.264, .001, .001, .004]]
    pinch = lambda a, y: -.013 * max(0, (y - .22) / .06) * math.exp(-((abs((a + 180) % 360 - 180) - 32) / 17) ** 2)
    shell(k, crown, m, n=48, thick=.003, inside=LINER, bump=pinch, soft=2)
    wide = (.066, .060, .078)[n]
    cols, rows = (48, 24, 12)[k.lod], (6, 4, 2)[k.lod]
    for off, flip in ((0, False), (-.0034, True)):
        vs = []
        for r in range(rows + 1):
            t = r / rows
            for i in range(cols):
                a = math.tau * i / cols
                y = .167 + .004 * t + (t ** 1.7) * (.026 * S(a) ** 2 - (.016 if n != 1 else .004) * max(C(a), 0) + (.010 if n != 1 else .018) * max(-C(a), 0)) * (1.35 if n == 2 else 1) + off
                vs.append((S(a) * (.0925 + wide * t * (1 - .10 * S(a) ** 2)), y, C(a) * (.1125 + wide * t)))
        fs = [(r * cols + i, (r + 1) * cols + i, (r + 1) * cols + (i + 1) % cols, r * cols + (i + 1) % cols) for r in range(rows) for i in range(cols)]
        k.add(vs, [f[::-1] for f in fs] if flip else fs, m if not flip else m.shade(.85), angle=60)
        if not flip:
            k.tube([(x, y - .0017, z) for x, y, z in vs[-cols:]], .0024, m.shade(.7), 5, close=True)
    band = FABRIC.of("17181b") if n == 0 else LEATHER.of("5b3820") if n == 2 else FABRIC.of("5a1f22")
    shell(k, [[.168, .0945, .1150, 0], [.192, .0920, .1120, 0]], band, soft=1)
    if n == 0:
        badge(k, crown, .180, 84, lambda: (k.box((.030, .020, .004), (0, 0, .003), band, bevel=.0015), k.box((.007, .023, .006), (0, 0, .004), band, bevel=.0015, fine=1)))
    elif n == 1:                                       # a feather in it
        badge(k, crown, .184, 78, lambda: [k.cut([(x, y) for x, y in sm([(0, -.010), (.009, .015), (.008, .045), (0, .066), (-.006, .040), (-.006, .010)], 3, True)], .0012, (i * .006, 0, .004 + i * .002), PAINT.of(c), (0, 0, -20 - 14 * i)) for i, c in enumerate(("3f6f7a", "c8862c"))])
    else:
        for i in range(9):
            badge(k, crown, .180, i * 40, lambda: k.cyl(.0055, .002, (0, 0, .003), STEEL, (90, 0, 0), 10, .0006, fine=1))


@wear("hard", 3)
def hard(k, n):
    rows = [[.168, .1030, .1240, .0], [.190, .1040, .1250, .0], [.226, .0920, .1120, .0], [.256, .0640, .0800, .0], [.271, .0300, .0380, .0], [.274, .001, .001, .0]]
    shell(k, rows, SHELL, n=40, thick=.0030, inside=SHELL.shade(.7))
    lip = lambda a: .010 + (.040 if n != 1 else .034) * max(C(R(a)), 0) ** 3 + (.022 if n == 1 else 0)
    cols = (44, 22, 12)[k.lod]
    for off, flip in ((0, False), (-.003, True)):
        vs = [(S(R(a)) * (.1030 + t * lip(a)), .169 - t * (.004 + .10 * (lip(a) - .010)) + off, C(R(a)) * (.1240 + t * lip(a))) for t in (0, .5, 1) for a in [360 * i / cols for i in range(cols)]]
        fs = [(r * cols + i, (r + 1) * cols + i, (r + 1) * cols + (i + 1) % cols, r * cols + (i + 1) % cols) for r in range(2) for i in range(cols)]
        k.add(vs, [f[::-1] for f in fs] if flip else fs, SHELL, angle=50)
        if not flip:
            k.tube([(x, y - .0015, z) for x, y, z in vs[-cols:]], .0022, SHELL, 5, close=True)
    for x, r in ((0, .011), (-.030, .0065), (.030, .0065)):      # ridges over the top
        k.tube([(x, y, z) for x, y, z in [(x, .196, .1215), (x, .226, .108), (x, .256, .076), (x, .2715 - abs(x) * .14, .030), (x, .2735 - abs(x) * .16, 0), (x, .2715 - abs(x) * .14, -.030), (x, .256, -.076), (x, .226, -.108), (x, .200, -.120)]], r, SHELL, 7, flat=.5)
    k.tube([(S(R(a)) * .090, .158, C(R(a)) * .108) for a in range(0, 360, 15)], .010, PLASTIC.of("d8d8d2"), 5, close=True, flat=.18, fine=1)
    k.cyl(.013, .014, (0, .156, -.114), BLACK, (90, 0, 0), 12, .002, fine=1)
    for a in range(45, 360, 90):
        k.tube([(S(R(a)) * .090, .160, C(R(a)) * .106), (S(R(a)) * .070, .215, C(R(a)) * .082), (0, .243, 0)], .009, FABRIC.of("30343a"), 5, flat=.15, fine=2)
    if n == 0:
        badge(k, rows, .205, 62, lambda: (k.cut(ci(0, 0, .016, n=18), .001, (0, 0, .001), PAINT.of("1f5f43")), k.text("LOCAL 88", .0055, (0, 0, .0017), PAINT.of("f2efe4"), font=FONT["plain"], depth=.0004, fine=1, res=1)))
        badge(k, rows, .203, -64, lambda: (k.box((.034, .020, .001), (0, 0, .001), PAINT.of("e2b52e"), bevel=.0004), k.text("HOLD FAST", .0052, (0, 0, .0017), PAINT.of("1c1d20"), font=FONT["plain"], depth=.0004, fine=1, res=1)))
    elif n == 2:                                       # a lamp and ear cups
        badge(k, rows, .200, 0, lambda: (k.box((.036, .026, .020), (0, 0, .012), BLACK, bevel=.004), k.cyl(.010, .004, (0, 0, .023), CHROME, (90, 0, 0), 14, .001), k.cyl(.0075, .003, (0, 0, .0245), Mat("ceramic", "f6f2e0"), (90, 0, 0), 12, 0)))
        line(k, rows, around(.186), .0085, FABRIC.of("202226"), .0016, close=True, flat=.18)
        for s in (-1, 1):
            k.cyl(.034, .030, (s * .102, .098, -.004), PLASTIC.of("a8291f"), (0, 0, 90), 20, .008)
            k.cyl(.036, .012, (s * .088, .098, -.004), LEATHER.of("121214"), (0, 0, 90), 20, .005)
            k.tube([(s * .114, .108, -.004), (s * .120, .150, -.002), (s * .108, .176, 0)], .0035, STEEL, 6)


# ----------------------------------------------------------------------------------------------------------------- masks
SKULL = [[-.010, .052, .080, .0], [.030, .076, .106, .0], [.075, .088, .112, .0], [.112, .090, .112, .0], [.146, .089, .111, .0], [.180, .083, .104, .0], [.212, .064, .080, .0], [.232, .034, .042, .0], [.238, .001, .001, .0]]


@wear("ski", 2)
def ski(k, n):
    rib = (lambda a, y: .0010 * C(R(a * 45))) if k.lod == 0 else None
    low = [[-.070, .070, .076, .012], [-.030, .069, .079, .007], [.010, .074, .094, .001], [.045, .083, .107, 0], [.080, .0880, .1100, 0], [.112, .0885, .1095, 0]]
    mid = [[.112, .0885, .1095, 0], [.146, .0880, .1085, 0]]
    top = [[.146, .0880, .1085, 0], [.180, .0830, .1020, 0], [.212, .0640, .0790, 0], [.233, .0330, .0410, 0], [.240, .001, .001, 0]]
    every = low + mid[1:] + top[1:]
    shell(k, low, WOOL, n=90 if k.lod == 0 else 36, bump=rib)
    shell(k, mid, WOOL, 54, 306, n=90 if k.lod == 0 else 36, bump=rib, soft=1)
    shell(k, top, WOOL, n=90 if k.lod == 0 else 36, bump=rib)
    if n == 0:
        eye = [(54 * C(R(t)), .129 + .017 * S(R(t))) for t in range(0, 360, 15)]
        line(k, every, eye, .0030, WOOL.shade(.55), .0010, close=True)
    else:                                              # two holes: a bridge of wool between them
        for s in (-1, 1):
            line(k, every, [(s * 27 + 21 * C(R(t)), .129 + .016 * S(R(t))) for t in range(0, 360, 20)], .0028, WOOL.shade(.45), .0010, close=True)
            line(k, every, [(s * 51, .113), (s * 51, .145)], .006, WOOL, .0002, flat=.4)
        line(k, every, [(0, .110), (0, .148)], .0075, WOOL, .0002, flat=.5)
        line(k, every, [(20 * C(R(t)), .042 + .008 * S(R(t))) for t in range(0, 360, 20)], .0026, WOOL.shade(.45), .0010, close=True, fine=1)
    line(k, every, [(0, y) for y in (.152, .180, .212, .233)] , .0013, WOOL.shade(.6), .0010, fine=1)
    line(k, every, around(-.066), .0030, WOOL.shade(.8), .0010, close=True, fine=1)


@wear("medic", 2)
def medic(k, n):
    m = FABRIC.of("ffffff", role="a")
    rows = [[.004, .0580, .0920, -.004], [.018, .0720, .1090, -.004], [.040, .0820, .1180, -.003], [.062, .0855, .1210, 0], [.086, .0855, .1170, 0], [.104, .0850, .1090, 0], [.110, .0850, .1070, 0]]
    fold = (lambda a, y: .0020 * (1 if int((y - .02) / .011) % 2 == 0 and .03 < y < .09 else 0)) if n == 0 else None
    shell(k, rows, m, -58, 58, n=44, thick=.0015, inside=m, bump=fold, soft=4)
    for y in (.108, .010):
        line(k, rows, around(y, -58, 58, 16), .0022, m.shade(.85), .0008, fine=1)
    line(k, rows, around(.106, -16, 16, 6), .0016, STEEL, .0018, fine=1)
    for s in (-1, 1):
        for y, b in ((.100, .104), (.018, .070)):
            k.tube([spot(rows, y, s * 58), (s * .0885, b + .004, .010), (s * .0890, .104, -.012)], .0014, PAINT.of("e8e8e4"), 4, least=3)
    if n == 1:                                         # a respirator with a valve
        badge(k, rows, .050, 24, lambda: (k.cyl(.0135, .008, (0, 0, .003), PLASTIC.of("d9dcdc"), (90, 0, 0), 16, .002), [k.box((.018, .0014, .001), (0, (i - 1) * .0045, .0075), BLACK, fine=1) for i in range(3)]))
        line(k, rows, [(0, .004), (0, .110)], .0016, m.shade(.8), .0006)


@wear("hockey", 3)
def hockey(k, n):
    m = SHELL
    rows = [[.000, .046, .086, -.006], [.030, .074, .112, -.004], [.075, .091, .1235, 0], [.105, .0935, .1240, 0], [.130, .0935, .1225, 0], [.175, .0890, .1170, 0], [.207, .0700, .0960, 0], [.216, .0560, .0800, 0]]
    shell(k, rows, m, -72, 72, n=54, thick=.0035, inside=LINER, bump=lambda a, y: .006 * math.exp(-((a / 13) ** 2) - ((y - .098) / .020) ** 2) - .003 * math.exp(-(((abs(a) - 25) / 13) ** 2) - ((y - .134) / .014) ** 2))
    line(k, rows, [(-72 + 144 * i / 16, .001) for i in range(17)] + [(72, .05), (72, .10), (72, .16), (72, .20)] + [(72 - 144 * i / 16, .215) for i in range(17)] + [(-72, .16), (-72, .10), (-72, .05)], .0022, m.shade(.8), 0, close=True)
    for s in (-1, 1):
        eye = [(s * (25 + 12 * C(R(t))), .134 + (.0095 - .003 * C(R(t))) * S(R(t))) for t in range(0, 360, 20)]
        line(k, rows, eye, .0020, m.shade(.7), .0004, close=True, fine=1)
        badge(k, rows, .134, s * 25, lambda: k.cut([(x, y) for x, y in ci(0, 0, .0205, n=18, sq=.45)], .004, (0, 0, .0012), PLASTIC.of("050506")))
        for i, (a, y) in enumerate([(7, .072), (16, .076), (25, .070), (11, .056), (20, .056), (7, .040), (15, .041), (9, .026), (34, .060), (31, .084), (42, .076), (16, .172), (30, .170), (9, .190), (23, .190), (45, .160)]):
            badge(k, rows, y, s * a, lambda: k.cyl(.0036, .003, (0, 0, .0006), PLASTIC.of("060607"), (90, 0, 0), 9, 0, fine=0 if i % 2 == 0 else 1))
        for y in (.060, .165):
            line(k, [[.0, .0900, .1090, 0], [.25, .0900, .1090, 0]], around(y, 66 if s > 0 else 180, 180 if s > 0 else 294, 12), .0075, LEATHER.of("151516"), .0010, flat=.2)
            badge(k, rows, y, s * 66, lambda: (k.box((.012, .018, .003), (0, 0, .002), LEATHER.of("3a2415"), bevel=.001, fine=1), k.cyl(.0030, .003, (0, 0, .004), STEEL, (90, 0, 0), 8, .0006, fine=1)))
    red = PAINT.of(("a81e1a", "1d3f7a", "16181b")[n])
    if n != 2:                                         # three marks
        badge(k, rows, .178, 0, lambda: k.cut([(-.012, .012), (.012, .012), (0, -.016)], .0012, (0, 0, .0008), red))
        for s in (-1, 1):
            badge(k, rows, .062, s * 47, lambda: k.cut([(-.007 * s, .010), (.009 * s, .012), (.002 * s, -.014)], .0012, (0, 0, .0008), red))
    else:                                              # stitches for every puck it stopped
        for a, y, t in ((-30, .180, 30), (14, .196, -20), (38, .100, 70), (-44, .066, 10), (-10, .018, 80), (28, .030, 40)):
            def one():
                k.tube([(-.012 * C(R(t)), -.012 * S(R(t)), .001), (.012 * C(R(t)), .012 * S(R(t)), .001)], .0009, red, 4, fine=1)
                for i in range(4):
                    x = -.009 + i * .006
                    k.tube([(x * C(R(t)) - .004 * S(R(t)), x * S(R(t)) + .004 * C(R(t)), .0012), (x * C(R(t)) + .004 * S(R(t)), x * S(R(t)) - .004 * C(R(t)), .0012)], .0008, red, 4, fine=1)
            badge(k, rows, y, a, one)


@wear("bear")
def bear(k, n):
    fur = RUBBER.of("ffffff", role="a")
    pale, dark = fur.shade(1.9), fur.shade(.45)
    head = [[-.080, .086, .092, .010], [-.040, .092, .104, .006], [.000, .106, .122, .002], [.055, .122, .137, .0], [.110, .127, .140, .0], [.165, .121, .134, .0], [.215, .098, .110, .002], [.250, .062, .070, .004], [.268, .024, .028, .006], [.271, .001, .001, .006]]
    tufts = (lambda a, y: .0034 * S(R(a * 13 + y * 2600)) * S(y * 190 + a * .06) + .010 * math.exp(-(((abs((a + 180) % 360 - 180) - 74) / 20) ** 2) - ((y - .045) / .030) ** 2) - .008 * math.exp(-(((abs((a + 180) % 360 - 180) - 23) / 11) ** 2) - ((y - .150) / .018) ** 2)) if k.lod < 2 else None
    shell(k, head, fur, n=60, bump=tufts, thick=.003, inside=LINER)
    k.ball(.052, (0, .074, .142), pale, 22, squash=(1.0, .78, .95))
    k.ball(.040, (0, .110, .132), fur, 16, squash=(.80, .85, 1.1))
    k.ball(.019, (0, .100, .190), RUBBER.of("0c0b0b"), 16, squash=(1.15, .78, .62))
    for s in (-1, 1):
        k.ball(.0045, (s * .009, .096, .199), RUBBER.of("000000"), 8, fine=1)
        k.tube([(0, .088, .192), (0, .072, .191), (s * .014, .058, .184), (s * .032, .062, .168), (s * .040, .072, .152)], .0020, dark, 5)
        k.ball(.0135, (s * .046, .148, .121), PLASTIC.of("050506"), 14, squash=(1, 1.1, .8))
        k.ball(.0030, (s * .043, .153, .131), Mat("ceramic", "ffffff"), 6, fine=1)
        k.tube([(s * .066, .160, .113), (s * .050, .169, .121), (s * .030, .163, .127)], .0065, fur.shade(.8), 6)
        k.ball(.040, (s * .094, .252, -.004), fur, 18, squash=(1, 1.02, .46))
        k.ball(.026, (s * .094, .250, .010), dark, 14, squash=(1, 1.02, .35))
        for i in range(5):
            k.cyl(.0014, .001, (s * (.020 + .008 * (i % 3)), .078 - .007 * (i // 2), .180 - .004 * (i % 3)), BLACK, (90, 0, 0), 6, 0, fine=2)
    k.box((.070, .012, .010), (0, .040, .150), Mat("rubber", "5d1c1e"), (10, 0, 0), bevel=.004)
    for i in range(6):
        if i in (0, 5):
            k.cyl(.0042, .016, (-.025 + i * .010, .050, .158), Mat("ceramic", "efe8d4"), (180, 0, 0), 8, 0, r2=.0008)
        else:
            k.box((.0072, .0080, .005), (-.025 + i * .010, .048, .158), Mat("ceramic", "efe8d4"), bevel=.0015, fine=1)


@wear("king")
def king(k, n):
    wax, grey = Mat("ceramic", "d6b797"), KNIT.of("a9a59c")
    face = [[-.030, .060, .080, .0], [.010, .080, .106, .0], [.060, .098, .121, .0], [.112, .106, .127, .0], [.160, .100, .121, .0], [.200, .090, .108, .0], [.235, .058, .068, .0], [.250, .001, .001, .0]]
    crease = lambda a, y: (-.006 * math.exp(-(((abs((a + 180) % 360 - 180) - 21) / 9) ** 2) - ((y - .132) / .013) ** 2) + .006 * math.exp(-(((abs((a + 180) % 360 - 180) - 36) / 13) ** 2) - ((y - .096) / .016) ** 2)
                           + .0014 * S(y * 900) * (1 if y > .165 and abs((a + 180) % 360 - 180) < 40 else 0)) if k.lod < 2 else None
    shell(k, face, wax, n=54, bump=(lambda a, y: crease(a, y)) if k.lod < 2 else None, thick=.003, inside=LINER)
    k.ball(.018, (0, .108, .134), wax, 12, squash=(.85, 1.9, .95))
    k.ball(.014, (0, .092, .144), wax.shade(.9), 12, squash=(1.25, .85, .9))
    for s in (-1, 1):
        k.ball(.012, (s * .039, .133, .116), PLASTIC.of("050506"), 12, squash=(1.35, .55, .6))
        for i in range(5):                             # brows
            k.tube([(s * (.018 + i * .010), .150 + .003 * i, .125 - .004 * i), (s * (.025 + i * .011), .163 + .001 * i, .128 - .005 * i)], [.0055, .0015], grey, 5, fine=0 if i % 2 == 0 else 1)
        for i in range(4):                             # the mustache
            k.tube([(s * .004, .080 - i * .002, .136), (s * (.024 + i * .002), .076 - i * .004, .130), (s * (.046 + i * .004), .060 - i * .006, .114)], [.0060, .0060, .0015], grey.shade(1.1 - .06 * i), 5, fine=0 if i < 2 else 1)
    many = (13, 7, 5)[k.lod]
    for row in range((3, 2, 1)[k.lod]):          # a beard of curls
        for i in range(many):
            a = -78 + 156 * i / (many - 1)
            t = 1 - abs(a) / 100
            x, z = S(R(a)) * (.090 - row * .010), C(R(a)) * (.112 - row * .006)
            y0 = .058 + abs(a) * .0006 - row * .022
            long = .040 + .055 * t
            k.tube([(x, y0, z), (x * 1.04 + .004 * (-1) ** i, y0 - long * .4, z * 1.06), (x * .88 - .005 * (-1) ** i, y0 - long * .75, z * 1.04), (x * .72, y0 - long, z * .94)], [q * (1, 1.6, 2.2)[k.lod] for q in (.0115, .0125, .0095, .0020)], grey.shade(.86 + .10 * ((i + row) % 3)), 6, least=4)
    gold = Mat("ceramic", "ffffff", role="a")
    ring = [[.186, .108, .127, 0], [.194, .110, .129, 0], [.216, .110, .129, 0], [.224, .108, .127, 0]]
    shell(k, ring, gold, thick=.004, inside=gold, soft=1)
    for y in (.190, .220):
        line(k, ring, around(y), .0032, gold, .0012, close=True)
    for i in range(10):
        a = i * 36
        big = i % 2 == 0
        badge(k, ring, .222, a, lambda: k.cut([(-.022, 0), (.022, 0), (.010, .018), (0, .052 if big else .034), (-.010, .018)], .0035, (0, 0, -.002), gold))
        p = spot(ring, .222, a)
        k.ball(.0062 if big else .0045, (p[0] * .985, .276 if big else .258, p[2] * .985), gold, 10)
        badge(k, ring, .205, a, lambda: (k.ball(.0075, (0, 0, .0015), Mat("chrome", ("a01828", "1a4f9c", "1b7a45")[i % 3]), 8, squash=(1, 1.2, .5)) if big else k.ball(.0042, (0, 0, .001), Mat("ceramic", "f4f0e4"), 8, fine=1)))


@wear("moon")
def moon(k, n):
    m = PAPER.of("ffffff", role="a")
    cols, rows = (36, 20, 12)[k.lod], (10, 6, 3)[k.lod]
    pits = [(.050, .040, .019), (-.060, .032, .013), (.012, -.088, .016), (-.034, .066, .009), (.074, -.030, .011), (-.082, -.026, .010), (.030, .088, .008), (-.050, -.066, .008), (.088, .024, .007)]

    def z(x, y):
        r = min(math.hypot(x / .116, y / .132), 1)
        h = .098 + .036 * (1 - r * r) ** .5
        h += .014 * math.exp(-((x / .016) ** 2) - ((y + .004) / .026) ** 2)
        for s in (-1, 1):
            h -= .007 * math.exp(-(((x - s * .040) / .016) ** 2) - ((y - .026) / .010) ** 2)
            h += .006 * math.exp(-(((x - s * .048) / .020) ** 2) - ((y + .022) / .016) ** 2)
        for a, b, c in pits:
            d = math.hypot(x - a, y - b) / c
            h += -.004 * math.exp(-(d ** 4)) + .0018 * math.exp(-((d - 1.15) / .25) ** 2)
        return h
    vs = [(0, .112, z(0, 0))]
    for r in range(1, rows + 1):
        for i in range(cols):
            a, q = math.tau * i / cols, S(math.pi / 2 * r / rows)
            x, y = C(a) * .116 * q, S(a) * .132 * q
            vs.append((x, .112 + y, z(x, y)))
    fs = [(0, 1 + i, 1 + (i + 1) % cols) for i in range(cols)] + [(1 + (r - 1) * cols + i, 1 + r * cols + i, 1 + r * cols + (i + 1) % cols, 1 + (r - 1) * cols + (i + 1) % cols) for r in range(1, rows) for i in range(cols)]
    k.add(vs, fs, m, angle=70)
    k.add([(x, y, zz - .004) for x, y, zz in vs], [f[::-1] for f in fs], m.shade(.6), angle=70)
    k.tube([(x, y, zz - .002) for x, y, zz in vs[-cols:]], .0026, m.shade(.85), 5, close=True)
    for s in (-1, 1):
        k.cut(ci(0, 0, .0165, n=18, sq=1.25), .003, (s * .040, .138, z(s * .040, .026) + .001), PLASTIC.of("050506"))
        k.tube([(s * .022, .166, z(s * .022, .054) + .001), (s * .040, .174, z(s * .040, .062) + .001), (s * .060, .166, z(s * .060, .054) + .001)], .0022, PAINT.of("35322c"), 5)
    k.tube([(x, .058 + 9 * x * x, z(x, -.054 + 9 * x * x) + .0008) for x in (-.036, -.024, -.012, 0, .012, .024, .036)], .0026, PAINT.of("35322c"), 5)
    line(k, [[.0, .0885, .1070, 0], [.25, .0885, .1070, 0]], around(.130, 40, 320, 24), .0040, FABRIC.of("17181a"), .0008, flat=.3)


# --------------------------------------------------------------------------------------------------------------- glasses
def frames(k, lens, wide, rim, glass, arms, bridge=.012, double=False, y0=.132, top=None):
    """lens: an outline around its own middle, (x, y). It follows the curve of the face."""
    bend = lambda x: .1075 - 2.6 * x * x
    for s in (-1, 1):
        p = [(s * (wide + x), y0 + y, bend(wide + x)) for x, y in lens]
        c = (s * wide, y0, bend(wide) + .001)
        m = len(p)
        f = [(m, i, (i + 1) % m) if s > 0 else (m, (i + 1) % m, i) for i in range(m)]
        k.add(p + [c], f, glass, angle=80)
        k.add(p + [c], [q[::-1] for q in f], glass, angle=80)
        if rim:
            k.tube(p, rim[0], rim[1], 6, close=True)
        if top:
            up = [q for q, (x, y) in zip(p, lens) if y > -.002]
            k.tube(sorted(up, key=lambda q: q[0]), top[0], top[1], 6)
        x1 = wide + max(x for x, _ in lens)
        k.tube([(s * x1, y0 + .008, bend(x1)), (s * (x1 + .006), y0 + .008, bend(x1) - .006), (s * .0885, y0 + .007, .055), (s * .0895, y0 + .004, .000), (s * .0880, y0 - .004, -.018), (s * .0850, y0 - .024, -.030)], arms[0], arms[1], 6, flat=.6)
        k.tube([(s * .010, y0 - .001, .108), (s * .0135, y0 - .010, .100)], .0022, Mat("ceramic", "d8d2c4"), 5, fine=1)
    k.tube([(-bridge, y0 + .004, bend(bridge)), (0, y0 + .007, .1085), (bridge, y0 + .004, bend(bridge))], (rim or top)[0], (rim or top)[1], 6)
    if double:
        k.tube([(-.030, y0 + .0185, bend(.03)), (0, y0 + .0190, .1085), (.030, y0 + .0185, bend(.03))], .0012, arms[1], 5)


BOX = [(-.024, .011), (-.020, .0165), (.0, .0180), (.022, .0180), (.028, .0145), (.026, .000), (.020, -.0135), (.008, -.0175), (-.010, -.0165), (-.020, -.010)]
DROP = sm([(-.022, .012), (-.008, .0175), (.012, .0180), (.026, .012), (.027, -.002), (.018, -.018), (.004, -.0235), (-.012, -.017), (-.021, -.003)], 2, True)
frame = PLASTIC.of("ffffff", role="a")


@wear("dark", 3)
def dark(k, n):
    if n == 0:
        frames(k, BOX, .0345, (.0030, frame), SMOKE, (.0032, frame), .010)
    elif n == 1:
        frames(k, DROP, .0345, (.0012, GOLD), SMOKE.of("241c14"), (.0014, GOLD), .012, double=True)
    else:                                              # one lens all the way round
        rows = [[.112, .0885, .1090, 0], [.130, .0925, .1130, 0], [.150, .0900, .1110, 0]]
        shell(k, rows, SMOKE, -62, 62, n=60, thick=.0015, inside=SMOKE, soft=2)
        line(k, rows, around(.150, -64, 64, 18), .0026, frame, 0)
        for s in (-1, 1):
            k.tube([spot(rows, .146, s * 63), (s * .0905, .138, .020), (s * .0890, .130, -.018), (s * .0855, .112, -.030)], .0036, frame, 6, flat=.55)


@wear("clear", 3)
def clear(k, n):
    if n == 0:
        frames(k, ci(0, 0, .0195, n=22), .0325, (.0014, frame), GLASS, (.0015, frame), .013)
    elif n == 1:
        frames(k, BOX, .0340, (.0026, frame), GLASS, (.0028, frame), .010)
    else:
        frames(k, BOX, .0340, (.0010, STEEL), GLASS, (.0026, frame), .010, top=(.0032, frame))
