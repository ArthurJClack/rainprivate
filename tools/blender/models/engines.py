"""What comes out of a car: engines on stands, gearboxes, turbos, brakes, springs, batteries. The end with the pulleys is +z here."""
import math

from kit import CAST, CHROME, FABRIC, PAINT, PLASTIC, RAW, RUBBER, RUST, STEEL, WOOD, ZINC, Mat
from .street import DARK, prop
from .tools import BLACK, TAU

ALLOY = CAST.of("a8aaa8")
IRONY = CAST.of("4a4642")
RED = PAINT.of("8c1f1a")
ORANGE = PLASTIC.of("e0651a")
HEAVY = "C:/Windows/Fonts/ariblk.ttf"


def bent(k, p):
    """A line through the points without the corners."""
    n = (4, 2, 1)[k.lod]
    if n == 1:
        return p
    q = [p[0]] + list(p) + [p[-1]]
    out = []
    for i in range(1, len(q) - 2):
        for j in range(n):
            t = j / n
            out.append(tuple(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(*q[i - 1:i + 3])))
    return out + [tuple(p[-1])]


def hull(points):
    p = sorted(set(points))
    def half(q):
        o = []
        for a in q:
            while len(o) > 1 and (o[-1][0] - o[-2][0]) * (a[1] - o[-2][1]) - (o[-1][1] - o[-2][1]) * (a[0] - o[-2][0]) <= 0:
                o.pop()
            o.append(a)
        return o[:-1]
    return half(p) + half(p[::-1])


def belt(k, wheels, z, w=.022):
    """Pulleys [(x, y, r)] and the belt that goes around all of them."""
    if k.lod == 2:
        return k.cyl(wheels[0][2], w, (wheels[0][0], wheels[0][1], z), DARK, (90, 0, 0), 14)
    for i, (x, y, r) in enumerate(wheels):
        k.lathe([(r * .3, -w * .6), (r, -w * .6), (r, -w * .3), (r * .92, 0), (r, w * .3), (r, w * .6), (r * .55, w * .6), (r * .5, w * .2), (r * .2, w * .2), (r * .2, w * .7), (0, w * .7)], (x, y, z), STEEL if i % 2 else DARK, (90, 0, 0), 24)
        k.bolt((x, y, z + w * .75), .011, turn=(90, 0, 0))
    m = (22, 14, 8)[k.lod]
    pts = [(x + math.cos(TAU * i / m) * (r + .003), y + math.sin(TAU * i / m) * (r + .003)) for x, y, r in wheels for i in range(m)]
    h = hull([(round(a, 4), round(b, 4)) for a, b in pts])
    n = len(h)
    v, f = [], []
    for x, y in h:
        v += [(x, y, z - w * .45), (x, y, z + w * .45)]
    for i in range(n):
        j = (i + 1) % n
        f.append((i * 2, i * 2 + 1, j * 2 + 1, j * 2))
    k.add(v, f, RUBBER, angle=50)
    k.add(v, [q[::-1] for q in f], RUBBER, angle=50)


def stand(k, y, back):
    """The red kind everybody lends out and nobody gets back."""
    for s in (-1, 1):
        k.box((.06, .06, .92), (s * .30, .10, .06), RED, taper=None)
        for z in (-.36, .48):
            k.cyl(.045, .032, (s * .30, .045, z), BLACK, (0, 0, 90), 14, fine=2)
            k.box((.05, .03, .06), (s * .30, .082, z), STEEL, fine=1)
    k.box((.66, .06, .06), (0, .10, -.40), RED)
    k.box((.07, y - .06, .07), (0, (y + .10) / 2, -.42), RED)
    k.tube([(0, .16, .18), (0, y * .62, -.40)], .022, RED, 8)
    k.box((.60, .05, .05), (0, .135, .18), RED)
    k.cyl(.05, .20, (0, y, -.42), RED, (90, 0, 0), 16)
    k.cyl(.10, .02, (0, y, back - .09), STEEL, (90, 0, 0), 20)
    for i in range(4):
        a = TAU * (i + .5) / 4
        k.tube([(math.cos(a) * .07, y + math.sin(a) * .07, back - .08), (math.cos(a) * .15, y + math.sin(a) * .13, back + .01)], .013, STEEL, 7, fine=2)
    k.tube(bent(k, [(0, y, -.52), (0, y + .02, -.56), (.24, y + .10, -.56)]), .011, CHROME, 7, fine=1)


def flywheel(k, y, z, r=.15):
    k.cyl(r, .022, (0, y, z), STEEL, (90, 0, 0), 32)
    k.cyl(r + .006, .010, (0, y, z), IRONY, (90, 0, 0), 32, fine=1)


def runner_bank(k, xs, start, end, r, mat, up=.10, fine=0):
    for z in xs:
        a, b = (start[0], start[1], z), (end[0], end[1], z * .92)
        k.tube([a, ((a[0] * .6 + b[0] * .4), max(a[1], b[1]) + up * .6, z), ((a[0] * .2 + b[0] * .8), max(a[1], b[1]) + up * .5, z * .95), b], r, mat, 9, fine=fine)


def plugs(k, zs, x, y, to, mat=RUBBER):
    """Wires from the plugs to where the spark comes from."""
    for i, z in enumerate(zs):
        k.cyl(.012, .05, (x, y + .02, z), mat, sides=8, fine=1)
        k.tube([(x, y + .045, z), (x * .8 + to[0] * .2, y + .09 + i * .006, z * .8 + to[2] * .2), (to[0], to[1] + .03, to[2]), to], .0055, mat, 6, fine=1)


def bolts(k, spots, turn=(0, 0, 0), r=.008):
    if k.lod:
        return
    for p in spots:
        k.bolt(p, r, turn=turn)


def inline(k, n, y, cover, w=.17, pitch=.098, tall=.30, block=ALLOY):
    """Block, head, cover, pan, headers on one side and intake on the other. Returns half its length."""
    l = pitch * n + .06
    k.box((w, tall, l), (0, y, 0), block, bevel=.010)
    for i in range(n):                                        # the bores show through
        z = (i - (n - 1) / 2) * pitch
        for s in (-1, 1):
            k.cyl(pitch * .44, tall * .52, (s * (w / 2 - pitch * .30), y + tall * .16, z), block.shade(.95), sides=14, fine=2 if s > 0 else 1)
        k.cyl(.013, .012, (w / 2 + .012, y - tall * .30, z), Mat("chrome", "c8b070"), (0, 0, 90), 10, fine=1)      # freeze plugs
    k.box((w + .02, .012, l + .02), (0, y - tall / 2, 0), STEEL, fine=1)
    k.box((w * .96, .10, l * .98), (0, y - tall / 2 - .05, 0), PAINT.of("23262a"), taper=(-.10, -.02), bevel=.012)
    k.box((w * .8, .07, l * .42), (0, y - tall / 2 - .12, -l * .22), PAINT.of("23262a"), bevel=.012)
    k.box((w * 1.02, .010, l), (0, y + tall / 2 + .004, 0), IRONY, fine=1)
    k.box((w * 1.0, .10, l * .99), (0, y + tall / 2 + .058, 0), ALLOY.shade(1.05), bevel=.008)
    top = y + tall / 2 + .108
    k.box((w * .80, .055, l * .95), (0, top + .027, 0), cover, bevel=.016)
    for i in range(4 * 2):
        z = (i // 2 - 1.5) * l * .28
        k.bolt(((-1 if i % 2 else 1) * w * .345, top + .056, z), .007)
    k.cyl(.028, .026, (w * .12, top + .066, -l * .32), BLACK, sides=14)       # where the oil goes in
    return l / 2


def headers(k, zs, x, y, side, out, mat, r=.019):
    """Tubes from the ports that meet at `out`."""
    k.box((.012, .06, max(zs) - min(zs) + .09), (x + side * .008, y, 0), STEEL)
    for i, z in enumerate(zs[::2] if k.lod == 2 else zs):
        k.tube(bent(k, [(x + side * .012, y, z), (x + side * .075, y - .005, z), (x + side * .105, y - .07, z * .8 + out[2] * .2), (out[0] + (i % 2 - .5) * .03, out[1] + .09, out[2] + (i // 2 - .5) * .03), (out[0], out[1], out[2])]), r, mat, 9)
    k.cyl(r * 1.9, .07, (out[0], out[1] - .03, out[2]), mat, sides=14, r2=r * 2.3)
    k.cyl(r * 2.9, .010, (out[0], out[1] - .068, out[2]), STEEL, sides=16)


def snail(k, at, r=.085, turn=(0, 0, 0), hot=RUST.of("6e4a38")):
    """A turbo. The cold side faces +z."""
    k.push(at, turn)
    for z, mat, s in ((.055, ALLOY.shade(1.1), 1.0), (-.055, hot, .92)):
        m = (20, 12, 7)[k.lod]
        pts, rs = [], []
        for i in range(m + 1):
            t = i / m
            a = math.radians(-90 + 330 * t)
            q = r * s * (.60 + .06 * t)
            pts.append((math.cos(a) * q, math.sin(a) * q, z))
            rs.append(r * s * (.20 + .24 * t))
        a = math.radians(240)
        pts.append((pts[-1][0] - math.sin(a) * r * 1.0, pts[-1][1] + math.cos(a) * r * 1.0, z))
        rs.append(rs[-1] * 1.02)
        k.tube(pts, rs, mat, 12)
        k.cyl(r * .62 * s, .05, (0, 0, z), mat, (90, 0, 0), 20)
    k.lathe([(r * .46, 0), (r * .46, .045), (r * .50, .05), (r * .43, .052), (r * .40, .02), (.004, .020)], (0, 0, .085), ALLOY, (90, 0, 0), 24)
    for i in range(9):                                        # the wheel in its mouth
        a = TAU * i / 9
        k.box((r * .32, .003, .02), (math.cos(a) * r * .22, math.sin(a) * r * .22, .118), CHROME, (0, 0, math.degrees(a)), bevel=0, fine=1)
    k.cyl(.012, .02, (0, 0, .122), CHROME, (90, 0, 0), 10, r2=.004, fine=1)
    k.cyl(r * .38, .07, (0, 0, 0), IRONY, (90, 0, 0), 16)
    k.lathe([(r * .44, 0), (r * .44, .04), (r * .60, .04), (r * .60, .052), (r * .38, .052), (r * .36, .01), (.004, .01)], (0, 0, -.080), hot, (90, 180, 0), 20)
    k.cyl(.032, .045, (r * .9, r * .95, .02), Mat("chrome", "c8b070"), (90, 0, 0), 16, fine=1)       # wastegate can
    k.tube([(r * .9, r * .95, 0), (r * .75, r * .5, -.05)], .004, STEEL, 6, fine=1)
    k.pop()


def alternator_(k, at, r=.062, turn=(0, 0, 0)):
    if k.lod == 2:
        return k.cyl(r, .11, at, ALLOY, (90 + turn[0], turn[1], turn[2]), 12)
    k.push(at, turn)
    k.lathe([(r * .6, -.07), (r * .95, -.055), (r, -.02), (r, .03), (r * .92, .05), (r * .5, .062), (.012, .062)], (0, 0, 0), ALLOY, (90, 0, 0), 20)
    for i in range(12):
        a = TAU * i / 12
        k.box((.018, .010, .004), (math.cos(a) * r * .72, math.sin(a) * r * .72, .057), DARK, (0, 0, math.degrees(a)), bevel=0, fine=1)
    k.cyl(r * 1.01, .018, (0, 0, .004), IRONY, (90, 0, 0), 20, fine=1)
    k.box((.025, .05, .03), (0, -r - .012, .02), ALLOY, bevel=.004)
    k.box((.025, .04, .03), (0, r + .010, .02), ALLOY, bevel=.004)
    k.cyl(.006, .02, (r * .5, 0, -.078), Mat("chrome", "d0a040"), (90, 0, 0), 8, fine=1)
    k.pop()


@prop("engine_out", 7)
def engine_out(k, n):
    """Seven ways to turn gasoline, or not, into noise."""
    y = .86
    if n in (0, 5):                                           # inline four; the diesel six out of a truck
        big = n == 5
        paint = (PAINT.of("a8201c"), PAINT.of("23262a"))[big]
        m = 6 if big else 4
        pitch = .118 if big else .098
        w = .21 if big else .17
        tall = .36 if big else .30
        block = PAINT.of("c8a02c") if big else ALLOY
        h = inline(k, m, y, paint, w, pitch, tall, block)
        zs = [(i - (m - 1) / 2) * pitch for i in range(m)]
        head = y + tall / 2 + .058
        if big:
            k.box((.07, .075, h * 1.75), (w / 2 + .035, head, 0), RUST.of("5a3c30"), bevel=.012)
            snail(k, (w / 2 + .15, head + .05, 0), .105)
            k.box((.09, .09, h * 1.7), (-w / 2 - .045, head, 0), block.shade(.9), bevel=.012)
            for z in zs:
                k.tube([(-w / 2 - .02, head + .12, z), (-w * .30, head + .13, z), (-w * .30, head + .05, z)], .005, STEEL, 6, fine=1)
            k.box((.09, .20, .26), (-w / 2 - .07, y - .02, .02), block.shade(.8), bevel=.01)       # the pump
            k.cyl(.048, .15, (-w / 2 - .09, y - .06, -.24), PAINT.of("d8d8d0"), sides=16)          # filters
            k.cyl(.048, .15, (w / 2 + .08, y - .14, -.20), PAINT.of("d8d8d0"), sides=16)
        else:
            headers(k, zs, w / 2, head, 1, (w / 2 + .10, y - .14, -.02), RUST.of("7a5444"))
            k.cyl(.032, h * 1.6, (-w / 2 - .19, head + .07, 0), ALLOY.shade(1.1), (90, 0, 0), 16)
            runner_bank(k, zs, (-w / 2, head), (-w / 2 - .17, head + .06), .021, ALLOY.shade(1.1), .02)
            k.cyl(.036, .05, (-w / 2 - .19, head + .07, h * .88), CHROME, (90, 0, 0), 18)
            k.cyl(.040, .09, (w / 2 + .03, y - .12, -h * .7), PAINT.of("d86a1c"), (0, 0, 70), 16)  # oil filter
            for z in zs:
                k.box((.034, .05, .034), (0, head + .11, z), BLACK, bevel=.005, fine=1)            # a coil over each plug
        c = y - tall * .30
        belt(k, [(0, c, .075), (-.10, y + tall * .22, .038), (.115, y + tall * .10, .034), (0, y + tall * .30, .046)], h + .05)
        alternator_(k, (-.10 - .012, y + tall * .22, h - .035), .055)
        k.box((w * .8, tall * .85, .035), (0, y + .02, h + .012), BLACK if not big else block.shade(.9), bevel=.01)
        flywheel(k, y - .03, -h - .02, .17 if big else .14)
        back = -h - .04
    elif n in (1, 2):                                         # V6, V8
        m = n + 2
        pitch = .112
        l = pitch * m + .07
        h = l / 2
        ang = 45 if m == 4 else 40
        paint = (PAINT.of("c25a1a"), PAINT.of("2456a0"))[n - 1]
        block = IRONY if n == 1 else paint
        k.box((.20, .26, l), (0, y - .05, 0), block, bevel=.012)
        k.box((.24, .016, l + .02), (0, y - .185, 0), STEEL, fine=1)
        k.box((.23, .10, l * .98), (0, y - .24, 0), CHROME if n == 2 else PAINT.of("23262a"), taper=(-.1, -.02), bevel=.012)
        k.box((.20, .07, l * .42), (0, y - .315, -l * .24), CHROME if n == 2 else PAINT.of("23262a"), bevel=.012)
        zs = [(i - (m - 1) / 2) * pitch for i in range(m)]
        for s in (-1, 1):
            k.push((0, y - .02, s * .012), (0, 0, -s * ang))
            k.box((.155, .20, l), (0, .13, 0), block, bevel=.010)
            k.box((.165, .085, l * .99), (0, .272, 0), block.shade(.9) if n == 2 else ALLOY, bevel=.008)
            cov = CHROME if n == 2 else PAINT.of("a8201c")
            k.box((.118, .065, l * .93), (0, .346, 0), cov, bevel=.018, taper=(.14, .02))
            for i in range(5):
                k.box((.10, .006, .008), (0, .380, (i - 2) * .035), cov.shade(.7), bevel=0, fine=1)
            if s > 0:
                k.cyl(.024, .025, (0, .385, l * .34), BLACK, sides=14)
            for z in zs:
                k.cyl(.009, .05, (s * .085, .235, z + .02), PAINT.of("e8e4d8"), (0, 0, 90), 8, fine=1)
            k.pop()
            x = s * (.272 * math.sin(math.radians(ang)) + .075)
            yy = y - .02 + .272 * math.cos(math.radians(ang)) - .055
            headers(k, zs, x, yy, s, (s * (abs(x) + .055), y - .20, -.06), (CHROME if n == 2 else RUST.of("7a5444")))
            for i, z in enumerate(zs):
                k.tube(bent(k, [(x + s * .02, yy + .03, z + .02), (x + s * .05, yy + .10, z + .01), (s * .14, y + .39, z * .5 - .05), (s * .02, y + .36, -h * .72)]), .0055, (RUBBER, RED)[n - 1], 6, fine=1)
        k.box((.17, .07, l * .86), (0, y + .195, 0), ALLOY.shade(1.1), bevel=.014)                 # the manifold in the valley
        for s in (-1, 1):
            for z in zs:
                k.box((.10, .045, .050), (s * .085, y + .20, z), ALLOY.shade(1.05), (0, 0, -s * 24), bevel=.010, fine=1)
        k.box((.12, .09, .15), (0, y + .27, .02), ALLOY if n == 2 else CAST.of("c8b88a"), bevel=.012)
        if n == 2:                                            # and the hat everyone wants
            k.lathe([(.05, 0), (.165, 0), (.175, .008), (.175, .014), (.165, .020), (.165, .062), (.175, .068), (.172, .078), (.10, .094), (.012, .096)], (0, y + .315, .02), CHROME, sides=32)
            k.cyl(.160, .040, (0, y + .357, .02), PAINT.of("d8cfb0"), sides=32, fine=1)
            k.cyl(.012, .02, (0, y + .420, .02), CHROME, sides=6)
        else:
            k.cyl(.042, .10, (0, y + .285, .13), BLACK, (90, 0, 0), 18)
            k.tube(bent(k, [(0, y + .285, .17), (.02, y + .29, .25), (.09, y + .28, .30)]), .042, RUBBER, 14)
        k.cyl(.040, .09, (0, y + .26, -h * .78), BLACK, sides=16, r2=.045)                         # distributor
        belt(k, [(0, y - .12, .085), (.17, y + .10, .040), (-.18, y + .07, .036), (0, y + .06, .058)], h + .06)
        alternator_(k, (.17, y + .10, h - .03), .058)
        k.cyl(.05, .07, (-.18, y + .07, h + .005), IRONY, (90, 0, 0), 16)
        k.box((.20, .24, .04), (0, y - .03, h + .015), ALLOY, bevel=.012)
        flywheel(k, y - .06, -h - .02, .165)
        back = -h - .04
    elif n == 3:                                              # flat four
        l, h = .36, .18
        k.box((.26, .24, l), (0, y, 0), ALLOY, bevel=.014)
        k.box((.006, .25, l + .01), (0, y, 0), ALLOY.shade(.6), bevel=0, fine=1)
        k.box((.30, .09, .26), (0, y - .16, -.02), PAINT.of("23262a"), taper=(-.12, -.06), bevel=.012)
        for s in (-1, 1):
            for z in (-.09, .09):
                k.cyl(.070, .10, (s * .17, y, z + s * .012), ALLOY.shade(.95), (0, 0, 90), 18)
            k.box((.10, .20, l * .98), (s * .265, y - .005, s * .012), ALLOY.shade(1.05), bevel=.010)
            k.box((.055, .19, l * .94), (s * .338, y - .005, s * .012), RED, bevel=.016)
            bolts(k, [(s * .368, y + dy, dz) for dy in (-.08, .07) for dz in (-.13, .13)], (0, 0, -s * 90))
            for z in (-.09, .09):
                k.tube(bent(k, [(s * .27, y + .10, z), (s * .25, y + .20, z), (s * .13, y + .25, z * .7), (s * .05, y + .25, z * .4)]), .024, ALLOY.shade(1.1), 10)
                k.tube(bent(k, [(s * .27, y - .10, z), (s * .27, y - .19, z * .9), (s * .20, y - .24, z * .5), (.06, y - .25, -.12)]), .019, RUST.of("7a5444"), 9)
        k.box((.14, .10, .20), (0, y + .25, 0), PAINT.of("a8201c"), bevel=.024)
        k.box((.20, .07, .20), (0, y + .345, -.03), ALLOY, bevel=.008)                             # the intercooler sits on top
        for i in range(12):
            k.box((.19, .055, .002), (0, y + .35, -.12 + i * .0165), DARK, bevel=0, fine=1)
        k.cyl(.034, .08, (0, y + .25, .13), CHROME, (90, 0, 0), 16)
        snail(k, (.20, y + .17, -.21), .070)
        belt(k, [(0, y - .02, .070), (.13, y + .17, .036), (-.12, y + .16, .040)], h + .06)
        alternator_(k, (.13, y + .17, h - .03), .055)
        k.box((.24, .20, .035), (0, y, h + .012), BLACK, bevel=.012)
        flywheel(k, y, -h - .02, .14)
        back = -h - .04
    elif n == 4:                                              # rotary: a stack of housings
        m = (28, 16, 10)[k.lod]
        out = []
        for i in range(m):
            a = TAU * i / m
            r = .155 + .022 * math.cos(2 * a)
            out.append((math.sin(a) * r * .92, math.cos(a) * r * 1.05))
        k.push((0, y, 0))
        for i, (d, c) in enumerate(((.05, IRONY), (.075, ALLOY), (.055, IRONY), (.075, ALLOY), (.05, IRONY))):
            z = (-.155, -.09, -.022, .046, .112)[i]
            k.cut([(a * (1.0 if i % 2 else 1.05), b * (1.0 if i % 2 else 1.05)) for a, b in out], d, (0, 0, z), c, bevel=.004)
        for i in range(12):
            a = TAU * (i + .5) / 12
            k.bolt((math.sin(a) * .143, math.cos(a) * .160, .140), .009, turn=(90, 0, 0))
        k.box((.24, .08, .26), (0, -.215, -.02), PAINT.of("23262a"), taper=(-.1, -.02), bevel=.012)
        for z in (-.09, .046):
            for q in (.035, -.035):
                k.tube(bent(k, [(-.13, .02 + q, z), (-.21, .05 + q, z), (-.24, .15 + q * .4, z), (-.20, .25, z * .8 + q * .4)]), .017, ALLOY.shade(1.1), 9)
            k.tube(bent(k, [(-.14, -.10, z), (-.22, -.11, z), (-.25, -.17, z * .5 - .04), (-.24, -.25, -.08)]), .026, RUST.of("7a5444"), 10)
            k.cyl(.007, .06, (.155, .04, z), PAINT.of("e8e4d8"), (0, 0, 90), 8, fine=1)
            k.cyl(.007, .06, (.155, -.03, z), PAINT.of("e8e4d8"), (0, 0, 90), 8, fine=1)
        k.box((.09, .08, .26), (-.17, .27, -.02), ALLOY.shade(1.1), bevel=.022)
        k.text("13R", .034, (-.17, .312, -.02), RED, (-90, 90, 0), HEAVY, .004, res=1, fine=1)
        k.cyl(.038, .06, (-.17, .27, .14), CHROME, (90, 0, 0), 18)
        k.lathe([(.03, 0), (.045, .02), (.045, .10), (.03, .115), (0, .115)], (.03, .16, .02), ALLOY)
        k.pop()
        belt(k, [(0, y, .072), (.13, y + .15, .036), (-.07, y + .17, .044)], .21)
        alternator_(k, (.13, y + .15, .11), .055)
        flywheel(k, y, -.20, .14)
        back = -.22
    else:                                                     # electric: one moving part
        k.push((0, y, 0))
        k.lathe([(.09, -.20), (.150, -.185), (.155, -.17), (.155, .15), (.145, .17), (.06, .18), (.06, .20), (.024, .20), (.024, .25), (0, .25)], (0, 0, 0), ALLOY.shade(1.1), (90, 0, 0), 32)
        for i in range(22):
            a = TAU * i / 22
            if not -.35 < math.sin(a) - 1 < .1:
                k.box((.018, .005, .29), (math.cos(a) * .160, math.sin(a) * .160, -.01), ALLOY, (0, 0, math.degrees(a)), bevel=0, fine=1)
        k.box((.26, .11, .31), (0, .185, -.01), ALLOY.shade(.95), bevel=.014)                      # inverter
        k.box((.22, .012, .27), (0, .246, -.01), DARK, bevel=.004)
        for i in range(8):
            k.box((.20, .012, .008), (0, .258, -.12 + i * .032), DARK, bevel=0, fine=1)
        k.pane(.09, .06, (.131, .185, .04), "sticker_2", (90, 0, 0), fine=1)
        for i in range(3):
            x = -.07 + i * .07
            k.cyl(.018, .035, (x, .19, .16), ORANGE.shade(.9), (90, 0, 0), 14)
            k.tube(bent(k, [(x, .19, .17), (x, .185, .23), (x * 1.1, .10, .27), (x * 1.4 + .10, -.04, .255), (x + .13, -.12, .20)]), .013, ORANGE, 9)
        k.box((.20, .05, .10), (0, -.165, -.05), ALLOY, bevel=.008)
        k.box((.17, .19, .11), (0, -.03, -.255), ALLOY.shade(.9), bevel=.02)                       # reduction gear
        k.pop()
        back = -.30
    stand(k, y, back)


@prop("gearbox", 3)
def gearbox(k, n):
    """Manual with its stick, automatic with its pan, a transfer case."""
    if n < 2:
        l = (.42, .50)[n]
        k.push((0, .20, 0))
        k.lathe([(.185, -.30), (.19, -.29), (.19, -.275), (.17, -.26), (.13, -.12), (.115, -.09)], (0, 0, 0), ALLOY, (90, 180, 0), 24)
        if n == 0:
            for i in range(10):
                a = TAU * i / 10
                k.box((.010, .03, .17), (math.sin(a) * .148, math.cos(a) * .148, .20), ALLOY, (0, 0, -math.degrees(a)), bevel=0, fine=1)
            k.box((.20, .23, .24), (0, 0, -.03), ALLOY, bevel=.018)
            for z in (-.10, -.03, .04):
                k.box((.215, .245, .010), (0, 0, z), ALLOY.shade(.9), bevel=.003, fine=1)
            k.box((.13, .15, .20), (0, .01, -.24), ALLOY, bevel=.02)
            k.box((.07, .05, .08), (0, .10, -.24), BLACK, bevel=.01)
            k.tube([(0, .12, -.24), (0, .22, -.26), (.01, .34, -.23)], [.010, .009, .007], CHROME, 10)
            k.ball(.026, (.01, .365, -.226), PAINT.of("16181a"), 18)
        else:
            k.lathe([(.13, -.10), (.13, .12), (.11, .16), (.07, .20), (.065, .34), (.05, .36), (0, .36)], (0, 0, 0), ALLOY, (90, 180, 0), 24)
            k.box((.27, .055, .27), (0, -.14, -.01), STEEL.of("8a8c88"), bevel=.012)
            bolts(k, [(x, -.105, z) for x in (-.125, .125) for z in (-.12, -.04, .06, .11)])
            k.tube([(.10, -.09, .08), (.19, .02, .02), (.20, .14, .06), (.18, .22, .16)], .010, STEEL, 8)
            k.cyl(.14, .06, (0, 0, .27), STEEL.shade(.8), (90, 0, 0), 28)
            k.box((.05, .04, .09), (-.13, .02, -.02), BLACK, bevel=.004)
        k.cyl(.030, .05, (0, .01 if n == 0 else 0, -.36 if n == 0 else -.37), STEEL, (90, 0, 0), 16)
        k.cyl(.013, .08, (0, 0, .31), CHROME, (90, 0, 0), 12)
        k.pop()
        for s in (-1, 1):                                     # chocked up on wood
            k.box((.09, .07, .30), (s * .12, .035, -.02 if n else 0), RAW, bevel=.003)
        k.box((.32, .05, .09), (0, .025, .24), RAW, bevel=.003)
    else:
        k.box((.22, .22, .16), (0, .125, .02), ALLOY, bevel=.03)
        k.box((.16, .18, .14), (.17, .11, .01), ALLOY, (0, 0, -14), bevel=.03)
        k.cyl(.075, .10, (0, .15, .13), ALLOY, (90, 0, 0), 20)
        k.cyl(.06, .10, (.18, .10, -.10), ALLOY, (90, 0, 0), 20)
        k.cyl(.06, .12, (0, .15, -.11), ALLOY, (90, 0, 0), 20)
        for x, y, z in ((0, .15, .20), (.18, .10, -.17), (0, .15, -.19)):
            k.cyl(.045, .02, (x, y, z), STEEL, (90, 0, 0), 18)
        for i in range(10):
            a = TAU * i / 10
            k.bolt((math.cos(a) * .098, .125 + math.sin(a) * .098, .102), .006, turn=(90, 0, 0))
        k.tube([(-.10, .20, .02), (-.15, .22, .02), (-.16, .32, .03)], .008, STEEL, 8)


@prop("turbo", 3)
def turbo(k, n):
    """One, two, or one that needs its own zip code."""
    if n == 1:
        for s in (-1, 1):
            snail(k, (s * .13, .095, 0), .080, (0, 180 if s < 0 else 0, 0))
        k.tube(bent(k, [(-.13, .17, .03), (-.05, .22, .03), (.05, .22, .03), (.13, .17, .03)]), .022, CHROME, 12)
    else:
        snail(k, (0, (.105, 0, .165)[n], 0), (.090, 0, .145)[n], hot=(RUST.of("6e4a38"), None, CHROME.of("b89a80"))[n])


@prop("blower", 2)
def blower(k, n):
    """Roots with its scoop, and a centrifugal one."""
    if n == 0:
        k.box((.30, .03, .46), (0, .015, 0), ALLOY, bevel=.006)
        k.box((.25, .20, .42), (0, .13, 0), ALLOY, bevel=.05)
        for i in range(9):
            for s in (-1, 1):
                k.box((.012, .13, .010), (s * .126, .13, -.18 + i * .045), ALLOY.shade(.9), bevel=0, fine=1)
        k.box((.20, .04, .24), (0, .245, -.03), ALLOY, bevel=.008)
        k.box((.24, .12, .30), (0, .325, -.03), CHROME, bevel=.03, taper=(.12, .1))
        for x in (-.066, 0, .066):
            k.cyl(.030, .012, (x, .33, .118), DARK, (90, 0, 0), 16)
            k.box((.056, .004, .004), (x, .33, .126), CHROME, bevel=0, fine=1)
        k.cyl(.06, .05, (0, .13, .23), IRONY, (90, 0, 0), 18)
        k.lathe([(.02, -.03), (.075, -.03), (.075, .03), (.05, .03), (.045, .01), (.015, .01), (.015, .03), (0, .03)], (0, .13, .29), CHROME, (90, 0, 0), 28)
        for i in range(24):
            a = TAU * i / 24
            k.box((.007, .008, .055), (math.cos(a) * .076, .13 + math.sin(a) * .076, .29), STEEL, (0, 0, math.degrees(a)), bevel=0, fine=1)
    else:
        snail(k, (0, .13, .03), .115, hot=ALLOY)
        k.box((.12, .12, .05), (0, .13, -.03), DARK, bevel=.012)
        k.cyl(.045, .06, (0, .13, -.15), CHROME, (90, 0, 0), 20)


@prop("radiator_car", 3)
def radiator_car(k, n):
    """Plastic tanks, all aluminum, and one that a deer found first."""
    w, h, d = ((.62, .40, .03), (.66, .42, .055), (.60, .40, .03))[n]
    metal = (ALLOY.shade(.8), ALLOY.shade(1.25), ALLOY.shade(.7))[n]
    tank = (BLACK, ALLOY.shade(1.25), BLACK)[n]
    def dent(x, y):
        return -.05 * math.exp(-((x + .08) ** 2 + (y - h * .55) ** 2) / .012) if n == 2 else 0.0
    m = (21, 11, 5)[k.lod]
    if k.lod < 2:
        for i in range(m):                                    # the tubes, and zigzag fins that are really just stripes
            y = .05 + (h - .06) * i / (m - 1)
            pts = [(-w / 2 + w * j / 8, y, dent(-w / 2 + w * j / 8, y)) for j in range(9)]
            k.tube(pts, .0045, metal, 5, flat=1.0)
    nx = (9, 7, 2)[k.lod]
    k.push((0, h / 2 + .03, 0), (90, 0, 0))
    k.sheet(w, h - .03, lambda u, v: dent(u * w / 2, h / 2 + .03 - v * h / 2), mat=metal.shade(.45), nx=nx, nz=nx)
    k.pop()
    for s in (-1, 1):
        k.box((.05, h, d * 1.7), (s * (w / 2 + .022), h / 2 + .02, 0), tank, bevel=.010)
        k.tube([(s * (w / 2 + .022), h * (.85 if s > 0 else .18), d), (s * (w / 2 + .022), h * (.85 if s > 0 else .18), d + .05)], .019, tank, 12)
        k.box((w, .014, d * 1.3), (0, .02 if s < 0 else h + .02, 0), metal, bevel=.002)
    k.cyl(.024, .02, (w / 2 + .022, h + .032, 0), CHROME if n == 1 else Mat("chrome", "b0a060"), sides=16)
    if n == 1:                                                # two fans
        for s in (-1, 1):
            k.push((s * w * .25, h / 2 + .02, -.05))
            k.tube(k.arc(.135, 0, 360, 24), .008, BLACK, 6, close=True)
            for i in range(7):
                k.box((.10, .034, .003), (math.cos(TAU * i / 7) * .08, math.sin(TAU * i / 7) * .08, 0), BLACK, (0, 28, math.degrees(TAU * i / 7)), bevel=0)
            k.cyl(.032, .03, (0, 0, 0), BLACK, (90, 0, 0), 16)
            k.pop()
    if n == 2:
        k.tube([(-.12, h * .45, -.03), (-.115, .10, .004), (-.11, .02, .02)], .003, PAINT.of("8ad04a"), 5, fine=1)
        k.cyl(.11, .003, (-.10, .0025, .04), PAINT.of("8ad04a"), sides=16)


@prop("car_battery", 3)
def car_battery(k, n):
    """Fresh, furry, and the light one that costs a paycheck."""
    c = (PLASTIC.of("1a1c1e"), PLASTIC.of("2a2a28"), PLASTIC.of("20242c"))[n]
    k.box((.24, .15, .17), (0, .075, 0), c, bevel=.006)
    lid = (PLASTIC.of("a82018"), PLASTIC.of("3a3a36"), PLASTIC.of("2a68c0"))[n]
    k.box((.245, .035, .175), (0, .165, 0), lid, bevel=.006)
    for s in (-1, 1):
        k.cyl(.010, .022, (s * .09, .192, .055), CAST.of("9a9a96"), sides=12, r2=.008)
        k.text("+" if s > 0 else "-", .018, (s * .055, .1835, .055), PAINT.of("e8e4d8"), (-90, 0, 0), HEAVY, 0, res=1, fine=1)
    k.tube([(-.07, .183, -.03), (-.06, .205, -.03), (.06, .205, -.03), (.07, .183, -.03)], .006, BLACK, 7, fine=1)
    k.box((.235, .075, .001), (0, .085, .0862), PAINT.of(("e8c02c", "a89a5a", "e8e8e4")[n]), bevel=0)
    k.text(("KRAKENVOLT", "KRAKENVOLT", "FEATHERCELL")[n], .017, (0, .098, .0870), PAINT.of("16181a"), font=HEAVY, depth=0, res=1, width=.21)
    k.text(("650 COLD AMPS", "550 COLD AMPS", "3.1 LB. YES, POUNDS.")[n], .009, (0, .066, .0870), PAINT.of("16181a"), font=HEAVY, depth=0, res=1, width=.19, fine=1)
    if n == 1:                                                # that blue green fur
        q = k.r
        for i in range(26):
            s = q.choice((-1, 1))
            k.ball(q.uniform(.004, .011), (s * .09 + q.gauss(0, .016), .186 + q.uniform(0, .012), .055 + q.gauss(0, .014)), PAINT.of(q.choice(("7ac0b0", "a8dcd0", "d8e8e0"))), 6, fine=0 if i % 2 else 1)


@prop("differential", 2)
def differential(k, n):
    c = (IRONY, PAINT.of("23262a"))[n]
    k.push((0, .15, 0))
    k.ball(.135, (0, 0, 0), c, 24, squash=(1, 1, .85))
    k.lathe([(.05, -.10), (.065, -.06), (.10, 0)], (0, 0, .19), c, (90, 180, 0), 20)
    k.cyl(.045, .03, (0, 0, .30), STEEL, (90, 0, 0), 16)
    k.cyl(.135, .016, (0, 0, -.095), c.shade(1.1), (90, 0, 0), 24)
    k.lathe([(.125, 0), (.11, .03), (.06, .05), (0, .055)], (0, 0, -.10), (c, CHROME)[n], (90, 180, 0), 24)
    for i in range(10):
        a = TAU * i / 10
        k.bolt((math.cos(a) * .118, math.sin(a) * .118, -.106), .008, turn=(-90, 0, 0))
    for s in (-1, 1):
        l = (.46, .16)[n]
        k.cyl(.040, l, (s * (.10 + l / 2), 0, 0), c, (0, 0, 90), 16)
        k.cyl(.075, .014, (s * (.10 + l), 0, 0), STEEL, (0, 0, 90), 20)
        if n == 0:
            k.box((.05, .02, .08), (s * .40, .046, 0), c, bevel=.004)
    if n == 1:
        k.pane(.10, .05, (0, .02, -.157), "sticker_1", (180, 0, 0), fine=1)
    k.pop()
    for s in (-1, 1):
        k.box((.09, .05, .22), (s * .16, .025, 0), RAW, bevel=.003)


def spring(k, r, y0, y1, turns, wire, mat, at=(0, 0, 0)):
    m = int(turns * (14, 8, 5)[k.lod])
    k.tube([(math.cos(TAU * turns * i / m) * r, y0 + (y1 - y0) * i / m, math.sin(TAU * turns * i / m) * r) for i in range(m + 1)], wire, mat, 8, at=at)


@prop("suspension", 4)
def suspension(k, n):
    """A strut, a pair of coilovers, leaf springs, an air bag. Lying about, the way they are found."""
    if n in (0, 3):
        k.box((.30, .02, .24), (0, .01, 0), WOOD.of("8a6a42"), bevel=.003)
        k.push((0, .02, 0))
        k.cyl(.030, .34, (0, .19, 0), DARK, sides=18)
        k.box((.05, .10, .045), (0, .06, .035), DARK, bevel=.004)
        for y in (.035, .085):
            k.cyl(.010, .06, (0, y, .05), STEEL, (0, 0, 90), 10, fine=1)
        k.cyl(.012, .24, (0, .46, 0), CHROME, sides=12)
        if n == 0:
            k.lathe([(.03, 0), (.085, .008), (.088, .02), (.03, .012)], (0, .28, 0), DARK, sides=24)
            spring(k, .070, .295, .545, 5.5, .0065, PAINT.of("23262a"))
        else:
            k.lathe([(.05, 0), (.078, .02), (.085, .06), (.074, .085), (.085, .115), (.083, .17), (.06, .195), (0, .195)], (0, .34, 0), RUBBER, sides=26)
            k.tube([(.05, .535, 0), (.10, .57, 0), (.16, .44, .04), (.14, .06, .08)], .004, PAINT.of("2456a0"), 6, fine=1)
        k.lathe([(.088, 0), (.088, .012), (.05, .03), (.02, .034), (0, .034)], (0, .545, 0), DARK, sides=24)
        for i in range(3):
            a = TAU * i / 3
            k.cyl(.005, .03, (math.cos(a) * .06, .575, math.sin(a) * .06), STEEL, sides=8, fine=1)
        k.pop()
    elif n == 1:
        for s, tilt in ((-1, 8), (1, -10)):
            k.push((s * .10, .056, 0), (90, tilt, 0))
            k.cyl(.026, .22, (0, -.10, 0), Mat("chrome", "d0a040"), sides=18)
            k.cyl(.0275, .12, (0, -.10, 0), Mat("chrome", "b88a30"), sides=18, fine=1)
            k.cyl(.011, .22, (0, .10, 0), CHROME, sides=12)
            for y in (-.045, -.025):
                k.cyl(.042, .012, (0, y, 0), PAINT.of("2456a0"), sides=16)
            spring(k, .048, -.035, .195, 6.5, .0062, PAINT.of("c81e1a"))
            k.cyl(.052, .012, (0, .20, 0), ALLOY, sides=20)
            k.cyl(.020, .030, (0, .225, 0), STEEL, (90, 0, 0), 14)
            k.cyl(.022, .034, (0, -.225, 0), STEEL, (90, 0, 0), 14)
            k.pop()
    else:
        for j in range(2):
            k.push((0, .02, -.05 + j * .13), (0, j * 7, 0))
            for i in range(5):
                l = 1.15 - i * .19
                m = (13, 8, 5)[k.lod]
                v, f = [], []
                for a in range(m):
                    x = -l / 2 + l * a / (m - 1)
                    y = .012 + i * .010 + .22 * (x / .575) ** 2 * .5
                    v += [(x, y, -.03), (x, y, .03), (x, y + .008, .03), (x, y + .008, -.03)]
                    if a:
                        b = a * 4
                        f += [(b - 4 + c, b - 4 + (c + 1) % 4, b + (c + 1) % 4, b + c) for c in range(4)]
                f += [(3, 2, 1, 0), (m * 4 - 4, m * 4 - 3, m * 4 - 2, m * 4 - 1)]
                k.add(v, [q[::-1] for q in f], RUST.of("5e463a") if i % 2 else IRONY, angle=30)
            for s in (-1, 1):
                k.cyl(.022, .064, (s * .59, .135, 0), IRONY, (90, 0, 0), 14)
            k.box((.05, .07, .075), (0, .035, 0), STEEL, bevel=.004)
            k.pop()


@prop("brake_part", 4)
def brake_part(k, n):
    """Disc with its caliper, a drum, a big kit, a stack that is done."""
    def disc(r, y, drilled, mat=STEEL, rust=False):
        face = RUST.of("7a5a48") if rust else mat
        if k.lod == 2:
            k.cyl(r, .024, (0, y, 0), face, sides=20)
            return k.cyl(r * .53, .03, (0, y + .026, 0), face, sides=12)
        k.lathe([(r * .55, -.012), (r, -.012), (r, -.004), (r * .97, -.003), (r * .97, .003), (r, .004), (r, .012), (r * .55, .012), (r * .53, .040), (r * .24, .042), (r * .22, .036), (r * .22, 0)], (0, y, 0), face, sides=36)
        for i in range(5):
            a = TAU * i / 5
            k.cyl(.007, .002, (math.cos(a) * r * .38, y + .042, math.sin(a) * r * .38), DARK, sides=8, fine=1)
        if drilled:
            for i in range(30):
                a = TAU * i / 30
                q = r * (.66, .77, .88)[i % 3]
                k.cyl(.005, .001, (math.cos(a) * q, y + .0126, math.sin(a) * q), DARK, sides=6, fine=1)
    def caliper(r, y, c, name=None, big=1.0):
        pts = []
        for a in range(-32, 33, 8):
            pts.append((math.cos(math.radians(a)) * r * 1.10, math.sin(math.radians(a)) * r * 1.10))
        for a in range(32, -33, -8):
            pts.append((math.cos(math.radians(a)) * r * .64, math.sin(math.radians(a)) * r * .64))
        k.cut(pts, .085 * big, (0, y, 0), c, (-90, 0, 0), bevel=.008)
        if name:
            k.text(name, .022, (r * .87, y + .0432 * big, 0), PAINT.of("f0ece0"), (-90, 90, 0), HEAVY, 0, res=1, width=r * .85)
        k.tube(bent(k, [(r * .8, y, r * .55), (r * .85, y + .03, r * .85), (r * .55, .01, r * 1.35)]), .005, RUBBER, 6, fine=1)
    if n in (0, 2):
        r = (.145, .19)[n // 2]
        y = .045
        disc(r, y, n == 2)
        caliper(r, y, (IRONY, PAINT.of("c8201c"))[n // 2], (None, "HALT!")[n // 2], (1, 1.0)[n // 2])
    elif n == 1:
        k.lathe([(.10, 0), (.15, 0), (.152, .006), (.146, .012), (.146, .058), (.150, .064), (.13, .080), (.05, .082), (.045, .076), (.012, .076)], (0, 0, 0), RUST.of("6a4a3a"), sides=36)
        for i in range(5):
            a = TAU * i / 5
            k.cyl(.0065, .025, (math.cos(a) * .065, .09, math.sin(a) * .065), STEEL, sides=8)
        k.push((.23, .0, .02), (0, 30, 0))                    # shoes
        for s in (-1, 1):
            a0 = 90 - s * 70
            pts = [(math.cos(math.radians(a)) * .105, math.sin(math.radians(a)) * .105) for a in range(-60, 61, 12)] + [(math.cos(math.radians(a)) * .085, math.sin(math.radians(a)) * .085) for a in range(60, -61, -12)]
            k.cut(pts, .035, (s * .02 - .03, .0185, s * .05), IRONY, (-90, 0, a0))
        k.pop()
    else:
        for i in range(5):
            k.push((k.r.uniform(-.012, .012), .013 + i * .045, k.r.uniform(-.012, .012)), (0, i * 31, 0))
            disc((.15, .14, .15, .135, .14)[i], 0, i == 3, rust=i % 2 == 0)
            k.pop()


@prop("exhaust", 3)
def exhaust(k, n):
    """A muffler with its pipes, a coffee can that is on purpose, a header."""
    if n == 0:
        k.loft([[(x, .10 + math.sin(TAU * i / 20) * .075 * f, math.cos(TAU * i / 20) * .13 * f) for i in range(20)][::(1, 1, 2)[k.lod]] for x, f in ((-.24, .5), (-.225, 1), (.225, 1), (.24, .5))], RUST.of("8a7264"))
        k.tube(bent(k, [(-.23, .10, 0), (-.40, .10, 0), (-.55, .16, .04), (-.80, .06, .05), (-1.05, .035, .05)]), .026, RUST.of("7a5444"), 12)
        k.tube(bent(k, [(.23, .10, -.03), (.36, .10, -.03), (.46, .06, .02), (.60, .05, .04)]), .026, RUST.of("8a6a58"), 12)
        k.cyl(.034, .12, (.62, .05, .045), CHROME, (0, 0, 90), 16)
    elif n == 1:
        k.cyl(.065, .40, (0, .067, 0), CHROME, (0, 0, 90), 28)
        for s in (-1, 1):
            k.lathe([(.067, 0), (.069, .004), (.069, .016), (.066, .020)], (s * .19 - .01, .067, 0), CHROME, (0, 0, -90), 28, fine=1)
        k.lathe([(.055, 0), (.062, .06), (.068, .075), (.055, .070), (.048, .01), (.004, .008)], (.20, .067, 0), Mat("chrome", "7a86c0"), (0, 0, -90), 28)
        k.tube(bent(k, [(-.20, .067, 0), (-.30, .067, 0), (-.40, .05, .05), (-.48, .035, .12)]), .026, Mat("chrome", "c0a878"), 12)
        k.cyl(.05, .008, (-.485, .036, .125), STEEL, (0, 60, 90), 16)
        k.pane(.13, .05, (0, .067, .0668), "sticker_4", fine=1)
    else:
        k.push((0, .06, 0))
        headers(k, [-.15, -.05, .05, .15], 0, .19, 1, (.16, .02, 0), CHROME.of("d8c8b0"), .021)
        k.pop()


@prop("alternator_part", 1)
def alternator_part(k, n):
    alternator_(k, (0, .075, 0), .066)
    k.lathe([(.01, 0), (.032, 0), (.032, .006), (.028, .010), (.032, .014), (.032, .020), (0, .020)], (0, .075, .064), STEEL, (90, 0, 0), 20)


@prop("starter", 1)
def starter(k, n):
    k.cyl(.040, .15, (0, .042, -.03), DARK, (90, 0, 0), 20)
    k.lathe([(.041, 0), (.050, .01), (.050, .05), (.030, .07), (.030, .09), (0, .09)], (0, .042, .045), ALLOY, (90, 0, 0), 20)
    k.cyl(.022, .10, (.012, .102, -.02), STEEL, (90, 0, 0), 16)
    k.box((.13, .06, .012), (0, .055, .055), ALLOY, bevel=.004)
    for s in (-1, 1):
        k.cyl(.0045, .02, (.012 + s * .010, .102, -.078), Mat("chrome", "b8702c"), (90, 0, 0), 8, fine=1)
    k.tube([(.012, .102, -.09), (.03, .07, -.11), (.0, .05, -.108)], .006, Mat("chrome", "b8702c"), 6, fine=1)


@prop("nitrous", 2)
def nitrous(k, n):
    """The blue bottle, alone and as a pair on a bracket."""
    for i in range(n + 1):
        x = (i - n / 2) * .21
        k.push((x, .0 if n == 0 else .10, 0), (0 if n == 0 else -62, 0, 0))
        k.lathe([(.05, 0), (.082, .006), (.086, .02), (.086, .42), (.078, .48), (.045, .525), (.024, .54), (.024, .56), (0, .56)], (0, 0, 0), PAINT.of("1c56b8"), sides=28)
        k.cyl(.016, .05, (0, .585, 0), Mat("chrome", "d0a040"), sides=12)
        k.cyl(.026, .018, (0, .618, 0), PAINT.of("c81e1a"), sides=14)
        k.tube(bent(k, [(.012, .59, 0), (.05, .59, 0), (.07, .56, .02)]), .006, CHROME, 7)
        k.cyl(.022, .014, (-.035, .59, .008), CHROME, (90, 0, 0), 16, fine=1)
        k.cyl(.019, .002, (-.035, .59, .016), PAINT.of("f0ece0"), (90, 0, 0), 16, fine=1)
        k.text("WHOOSH", .040, (0, .27, .0868), PAINT.of("f0ece0"), (0, 0, 90), HEAVY, 0, res=1, width=.26)
        k.pop()
    if n:
        k.box((.46, .02, .24), (0, .01, -.16), DARK, bevel=.004)
        for z in (-.09, -.30):
            k.box((.44, .10, .02), (0, .06 + (.0 if z > -.2 else .09), z), STEEL, bevel=.003)


@prop("driveshaft", 1)
def driveshaft(k, n):
    k.cyl(.038, 1.25, (0, .045, 0), DARK, (0, 0, 90), 20)
    for s in (-1, 1):
        k.cyl(.040, .03, (s * .60, .045, 0), STEEL, (0, 0, 90), 20)
        k.box((.05, .02, .05), (s * .66, .062, 0), IRONY, bevel=.004)
        k.box((.05, .02, .05), (s * .66, .028, 0), IRONY, bevel=.004)
        k.cyl(.010, .085, (s * .68, .045, 0), STEEL, sides=10)
        k.cyl(.010, .085, (s * .68, .045, 0), STEEL, (90, 0, 0), 10)
        k.cyl(.042, .012, (s * .72, .045, 0), IRONY, (0, 0, 90), 18)
    k.box((.03, .003, .02), (.35, .0835, 0), ZINC, bevel=0, fine=1)


@prop("fuel_cell", 2)
def fuel_cell(k, n):
    if n == 0:                                                # out of an ordinary car
        k.soft((.78, .22, .48), (0, .12, 0), PLASTIC.of("23262a"), puff=.08, round_=.35, n=8)
        for x in (-.2, .2):
            k.box((.045, .008, .50), (x, .236, 0), STEEL, bevel=.002)
        k.cyl(.07, .02, (0, .24, .04), STEEL, sides=20)
        k.tube(bent(k, [(.36, .16, -.05), (.46, .20, -.08), (.52, .34, -.10), (.60, .42, -.10)]), .024, STEEL, 12)
        k.cyl(.032, .04, (.615, .435, -.10), BLACK, (0, 0, -52), 16)
    else:
        k.box((.60, .26, .42), (0, .15, 0), PAINT.of("23262a"), bevel=.012)
        for s in (-1, 1):
            k.box((.62, .025, .025), (0, .022, s * .20), ALLOY, bevel=.002)
            k.box((.62, .025, .025), (0, .282, s * .20), ALLOY, bevel=.002)
            for z in (-1, 1):
                k.box((.025, .25, .025), (s * .305, .15, z * .20), ALLOY, bevel=.002)
        k.cyl(.075, .012, (-.12, .29, 0), ALLOY, sides=24)
        bolts(k, [(-.12 + math.cos(TAU * i / 8) * .062, .297, math.sin(TAU * i / 8) * .062) for i in range(8)], r=.006)
        k.cyl(.045, .03, (-.12, .305, 0), PAINT.of("c81e1a"), sides=16)
        k.text("GASOLINE", .055, (0, .17, .2105), PAINT.of("f0c02c"), font=HEAVY, depth=0, res=1)
        k.text("NO SMOKING. NOT EVEN YOU, DAVE.", .016, (0, .10, .2105), PAINT.of("f0c02c"), font=HEAVY, depth=0, res=1, width=.44, fine=1)


@prop("ecu", 2)
def ecu(k, n):
    c = (ALLOY, PAINT.of("a8201c"))[n]
    k.box((.16, .032, .12), (0, .018, 0), c, bevel=.004)
    for i in range(7):
        k.box((.010, .006, .11), (-.06 + i * .02, .036, 0), c, bevel=.001, fine=1)
    k.box((.10, .024, .02), (0, .018, .066), BLACK, bevel=.002)
    q = k.r
    for i in range(7):
        x = -.04 + i * .013
        k.tube([(x, .018, .072), (x * 1.2, .016, .11), (x * .6 + q.uniform(-.02, .02), .010, .15), (q.uniform(-.05, .05), .006, .20)], .0022, PAINT.of(("c81e1a", "2456a0", "e8c02c", "2a8a3a", "16181a", "e8e4d8", "c25a1a")[i]), 5, fine=0 if i % 2 else 1)
    if n:
        k.text("STAGE 2", .016, (0, .0402, 0), PAINT.of("f0ece0"), (-90, 0, 0), HEAVY, 0, res=1)


@prop("parts_pile", 2)
def parts_pile(k, n):
    """Somebody is going to put that back together."""
    q = k.r
    k.box((1.1, .004, .85), (0, .003, 0), FABRIC.of("3a5a7a") if n else Mat("cardboard", "a88458"), (0, 4, 0), bevel=0)
    for i in range(4 + n):                                    # pistons in a row, in order, for now
        k.push((-.38 + i * .13, .006, .26), (0, q.uniform(-20, 20), 0))
        if k.lod == 2:
            k.cyl(.043, .062, (0, .031, 0), ALLOY.shade(1.1), sides=10)
        else:
            k.lathe([(.036, .0), (.043, .012), (.043, .040), (.041, .042), (.043, .046), (.041, .050), (.043, .054), (.043, .062), (.038, .062), (0, .060)], (0, 0, 0), ALLOY.shade(1.1), sides=20)
        k.pop()
        k.push((-.38 + i * .13, .018, .10), (0, q.uniform(-8, 8), 0))
        k.cut([(-.010, -.05), (-.028, -.075), (-.028, -.10), (.028, -.10), (.028, -.075), (.010, -.05), (.008, .05), (.018, .065), (.012, .085), (-.012, .085), (-.018, .065), (-.008, .05)], .018, mat=IRONY, turn=(-90, 0, 0), bevel=.003)
        k.pop()
    k.push((.05, .045, -.10), (0, 12, 90))                    # the crank
    k.cyl(.024, .52, (0, 0, 0), STEEL, sides=14)
    for i in range(4):
        a = (0, 180, 180, 0)[i]
        k.push((0, -.18 + i * .12, 0), (0, a, 0))
        k.cut(k.rounded(.10, .066, .028, 3), .016, (.026, .020, 0), IRONY, (90, 0, 0))
        k.cut(k.rounded(.10, .066, .028, 3), .016, (.026, -.020, 0), IRONY, (90, 0, 0))
        k.pop()
    k.pop()
    k.push((-.20, .05, -.30), (0, -8, 0))                     # head, upside down
    k.box((.44, .085, .16), (0, 0, 0), ALLOY, bevel=.006)
    for i in range(4):
        for s in (-1, 1):
            k.cyl(.017, .003, (-.155 + i * .103, .043, s * .024), IRONY, sides=12, fine=1)
        k.tube(k.arc(.044, 0, 360, 16, "xz", (-.155 + i * .103, .0435, 0)), .0015, DARK, 4, close=True, fine=1)
    k.pop()
    for i in range(16):
        k.bolt((.28 + q.uniform(-.09, .09), .010, .30 + q.uniform(-.05, .05)), q.uniform(.006, .010), fine=2)
    k.push((.40, .0, -.26))
    k.lathe([(.10, 0), (.13, .05), (.134, .054), (.125, .05), (.098, .006), (0, .006)], (0, 0, 0), STEEL, sides=24)
    k.cyl(.118, .002, (0, .035, 0), PAINT.of("1a120a"), sides=24)
    k.pop()
