"""Guns and what goes on them: data/gunsmith.json, docs/systems/gunsmith.md. Every model fills the boxes of its row there, so bores,
clamps, lenses and hands fit. Axes are the gun's: x right, y up, the muzzle toward -z. Zero: the grip for a gun, the middle of the clamp
for sights, lights and grips, the back end for barrels, stocks and magazines, the front of the barrel for what goes on it.
A piece that moves by itself is a model of its own: harbor_9, harbor_9__slide, harbor_9__trigger."""
import math

from kit import CAST, CHROME, FABRIC, GLASS, PAINT, PAPER, PLASTIC, RUBBER, STEEL, WOOD, Mat, glow
from . import model
from .tools import BRASS, HEAVY, SANS, TAU, ring, rod

GUNMETAL = Mat("cast", "2b2d31", wear=.45)       # parkerized
BLUED = Mat("steel", "34383f", wear=.5)
MATTE = Mat("cast", "191a1c", wear=.35)
STAINLESS = Mat("steel", "9a9da0", wear=.4)
POLY = Mat("grip", "202124", wear=.2)
SMOOTH = Mat("plastic", "1c1d1f", wear=.3)
RUB = Mat("rubber", "141415")
WALNUT = Mat("wood", "6a3a1e", wear=.35)
HOLE = Mat("rubber", "040404")
WHITE = PAINT.of("d8d8d2")
DOT = glow("60e868", .7)
LENS = Mat("chrome", "2a1c4a", wear=0)


def g_(name):
    return model("guns", name, 1)


def side(k, pts, w, mat, x=0.0, bevel=.0015, fine=0):
    """A shape seen from the side, (z, y), w wide."""
    k.push((x, 0, 0), (0, -90, 0))
    k.cut(pts, w, (0, 0, 0), mat, bevel=min(bevel, w * .3), fine=fine)
    k.pop()


def end(k, pts, z0, z1, mat, bevel=.0008, fine=0):
    """A shape seen from behind, (x, y), from z0 to z1."""
    k.cut(pts, abs(z1 - z0), (0, 0, (z0 + z1) / 2), mat, bevel=bevel, fine=fine)


def out(k, at, profile, mat, sides=22, fine=0, squash=(1, 1), angle=38.0):
    """Turned on a lathe, going toward the muzzle from `at`: (radius, how far forward)."""
    k.push(at, (-90, 0, 0))
    k.lathe(profile, (0, 0, 0), mat, sides=sides, fine=fine, squash=squash, angle=angle)
    k.pop()


def barrel(k, at, long, r, hole, mat=GUNMETAL, crown=.0012, sides=22, back=True, deep=.018):
    """A round barrel with its crown and a bore that goes in."""
    out(k, at, ([(0, 0)] if back else []) + [(r, 0), (r, long - crown), (r - crown, long), (hole + .0008, long), (hole, long - .0008), (hole, long - deep)], mat, sides)
    out(k, at, [(hole, long - deep), (0, long - deep)], HOLE, 12)


def pin(k, x, y, z, r=.0022, mat=STEEL, fine=1, slot=False):
    s = 1 if x > 0 else -1
    k.cyl(r, .0012, (x, y, z), mat, (0, 0, 90), sides=10, bevel=.0003, fine=fine)
    if slot:
        k.box((.0004, .0006, r * 1.5), (x + s * .0007, y, z), HOLE, (k.r.uniform(0, 90), 0, 0), bevel=0, fine=1)


def word(k, t, size, x, y, z, mat=WHITE, fine=1, font=SANS):
    k.text(t, size, (x, y, z), mat, (0, 90 if x > 0 else -90, 0), font=font, depth=0, fine=fine)


def grooves(k, z0, z1, many, y0, y1, x, lean=0.0, mat=HOLE, w=.0013, fine=0):
    """Cut into both sides for the fingers."""
    for i in range(many):
        z = z0 + (z1 - z0) * i / max(many - 1, 1)
        for s in (-1, 1):
            k.box((.0006, y1 - y0, w), (s * x, (y0 + y1) / 2, z), mat, (lean, 0, 0), bevel=0, fine=fine)


def checker(k, pts, x, step=.0042, mat=POLY, size=.0024, fine=0):
    """Rows of little pyramids on both sides, inside the outline (z, y)."""
    n = len(pts)

    def inside(z, y):
        c = False
        for i in range(n):
            a, b = pts[i], pts[i - 1]
            if (a[1] > y) != (b[1] > y) and z < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0]:
                c = not c
        return c
    if k.lod > 0:
        return
    zs, ys = [p[0] for p in pts], [p[1] for p in pts]
    v, f = [], []
    j = 0
    y = min(ys)
    while y < max(ys):
        z = min(zs) + (step / 2 if j % 2 else 0)
        while z < max(zs):
            if inside(z, y):
                for s in (-1, 1):
                    b = len(v)
                    h = size / 2
                    v += [(s * x, y - h, z), (s * x, y, z + h), (s * x, y + h, z), (s * x, y, z - h), (s * (x + .0006), y, z)]
                    for i in range(4):
                        q = (b + i, b + (i + 1) % 4, b + 4)
                        f.append(q if s < 0 else q[::-1])
            z += step
        y += step / 2
        j += 1
    if v:
        k.add(v, f, mat.of(wear=0).shade(.8), angle=5)


def rail(k, y, z0, z1, mat=MATTE, x=0.0, turn=0):
    """A mil rail with its teeth, their tops at y (from z0 to z1)."""
    k.push((x, y, 0), (0, 0, turn))
    end(k, [(-.0078, -.0072), (.0078, -.0072), (.0078, -.0052), (.0104, -.0036), (.0082, -.0030), (-.0082, -.0030), (-.0104, -.0036), (-.0078, -.0052)] if k.lod < 1 else [(-.0104, -.007), (.0104, -.007), (.0104, -.001), (-.0104, -.001)], z0, z1, mat, 0)
    n = max(int(round(abs(z1 - z0) / .01)), 1)
    for i in range(n):
        z = min(z0, z1) + (i + .5) * abs(z1 - z0) / n
        end(k, [(-.0106, -.0030), (.0106, -.0030), (.0106, -.0021), (.0085, 0), (-.0085, 0), (-.0106, -.0021)], z - .0026, z + .0026, mat, 0, fine=1)
    k.pop()


def guard(k, pts, w=.011, thick=.0035, mat=GUNMETAL):
    """The bow round the trigger, (z, y)."""
    k.push((0, 0, 0), (0, -90, 0))
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        l = math.hypot(b[0] - a[0], b[1] - a[1])
        k.box((l + thick * .8, thick, w), ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0), mat, (0, 0, math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))), bevel=.0012)
    k.pop()


def trigger(k, z, top, low, mat=GUNMETAL, w=.006, safety=False):
    """Hangs from (top, z), curved."""
    h = top - low
    side(k, [(z + .004, top), (z - .003, top), (z - .0045, top - h * .35), (z - .0040, top - h * .7), (z - .0062, low), (z - .0035, low - .0004), (z - .0005, top - h * .62), (z + .0006, top - h * .3)], w, mat, bevel=.0010)
    if safety:
        side(k, [(z - .0030, top - h * .25), (z - .0056, top - h * .4), (z - .0056, top - h * .75), (z - .0030, top - h * .7)], w * .35, SMOOTH, bevel=.0004, fine=2)


def shell(k, z, y, x=0.0, r=.0048, long=.019, tip="b87a48", turn=(0, 0, 0)):
    k.push((x, y, z), turn)
    out(k, (0, 0, 0), [(0, 0), (r, 0), (r, long), (r * .92, long + .001)], BRASS, 10, 1)
    out(k, (0, 0, -long), [(r * .9, 0), (r * .8, .005), (r * .4, .009), (0, .010)], Mat("chrome", tip), 10, 1)
    k.pop()


# ---------------------------------------------------------------------------------------------------------- harbor 9
H9_GRIP = [(-.0245, .040), (-.0215, .020), (-.0185, .004), (-.0145, -.010), (-.0135, -.018), (-.0075, -.030), (-.0065, -.038), (.0000, -.052), (.0015, -.069), (.0495, -.0735), (.0470, -.060), (.0415, -.040), (.0370, -.018), (.0335, .002), (.0300, .020), (.0310, .034), (.0400, .043), (.0475, .0505), (.0470, .0560), (.0300, .0605), (-.0245, .0605)]


@g_("harbor_9")
def harbor_9(k, n):
    side(k, H9_GRIP, .0290, POLY, bevel=.0055)
    checker(k, [(-.012, .012), (.030, .012), (.045, -.066), (.006, -.063)], .0145)
    side(k, [(-.1320, .0400), (-.1320, .0605), (-.0200, .0605), (-.0200, .0340), (-.0700, .0360), (-.0760, .0400)], .0240, POLY, bevel=.0022)
    for z in (-.087, -.099, -.111, -.123):                       # the rail under the dust cover
        k.box((.0190, .0040, .0065), (0, .0372, z + .003), POLY, bevel=.0008)
    k.box((.0150, .0060, .046), (0, .0390, -.105), POLY, bevel=.0008)
    guard(k, [(-.074, .038), (-.0705, .020), (-.0640, .0125), (-.0540, .0115), (-.0240, .0115), (-.0170, .0140)], .0120, .0040, POLY)
    for s in (-1, 1):
        k.box((.0018, .0045, .0180), (s * .0128, .0505, -.045), GUNMETAL, bevel=.0005)                # takedown
        pin(k, s * .0123, .0465, -.0060)
        pin(k, s * .0123, .0540, -.0300, .0018)
        pin(k, s * .0140, .0420, .0180, .0018)
    side(k, [(-.030, .0520), (-.006, .0530), (.002, .0480), (-.004, .0465), (-.028, .0485)], .0022, GUNMETAL, -.0136, .0006)           # slide stop
    k.cyl(.0046, .0030, (-.0148, .0160, -.0110), POLY, (0, 0, 90), sides=14, bevel=.0008)
    k.box((.0014, .0062, .0200), (0, .0385, -.0980), STEEL, bevel=.0002, fine=2)
    word(k, "K40718", .0030, .01215, .0440, -.0980)
    # inside: the barrel, its hood in the port, the spring's rod
    barrel(k, (0, .076, -.045), .1005, .0070, .0046, STAINLESS)
    k.box((.0150, .0130, .030), (0, .0800, -.0520), STAINLESS, bevel=.0012)
    out(k, (0, .0625, -.120), [(0, 0), (.0042, 0), (.0042, .0235), (.0030, .0245), (.0012, .0245), (0, .0235)], GUNMETAL, 12)


@g_("harbor_9__slide")
def harbor_9_slide(k, n):
    x, lo, hi, top = .01275, .0610, .0885, .0950
    sec = [(-x, lo), (x, lo), (x, hi), (.0092, top), (-.0092, top), (-x, hi)]
    end(k, sec, -.0350, .0310, GUNMETAL, .0010)
    end(k, sec, -.1440, -.0690, GUNMETAL, .0022)
    # round the port, open on the right and on top
    end(k, [(-x, lo), (x, lo), (x, .0740), (.0085, .0740), (.0085, .0700), (-.0085, .0700), (-.0085, .0880), (-.0020, .0885), (-.0020, top), (-.0092, top), (-x, hi)], -.0690, -.0350, GUNMETAL, 0)
    k.box((.0030, .0045, .0270), (.0112, .0850, -.0210), STEEL, bevel=.0006)            # extractor
    for i in range(7):
        z = .0265 - i * .0050
        for s in (-1, 1):
            k.box((.0008, .0220, .0020), (s * .01275, .0765, z), HOLE, (-9, 0, 0), bevel=0)
            if i < 5:
                k.box((.0008, .0200, .0020), (s * .01275, .0765, -.1140 - i * .0050), HOLE, (-9, 0, 0), bevel=0, fine=1)
    k.box((.0185, .0245, .0015), (0, .0770, .0313), MATTE, bevel=.0005)
    k.cyl(.0032, .0016, (0, .0775, .0325), STEEL, (90, 0, 0), sides=12, bevel=.0003, fine=2)
    out(k, (0, .076, -.1425), [(.0088, 0), (.0088, .0018), (.0074, .0018), (.0074, -.004)], MATTE, 20)
    word(k, "HARBOR 9", .0068, -.0129, .0790, -.0930, fine=2, font=HEAVY)
    word(k, "PORT HALLOWAY ARMS CO.", .0028, -.0129, .0700, -.0930)
    word(k, "9 MM", .0046, .0129, .0790, -.0860)


@g_("harbor_9__trigger")
def harbor_9_trigger(k, n):
    trigger(k, -.0330, .0410, .0170, SMOOTH, .0064, True)


# ------------------------------------------------------------------------------------------------------- tillicum six
SIX_GRIP = [(-.0040, .0240), (-.0045, .0100), (.0015, .0020), (.0040, -.0080), (.0020, -.0180), (.0080, -.0300), (.0180, -.0480), (.0200, -.0740), (.0680, -.0700), (.0640, -.0560), (.0520, -.0360), (.0420, -.0140), (.0370, .0040), (.0350, .0180), (.0290, .0260), (.0120, .0280)]


@g_("tillicum_six")
def tillicum_six(k, n):
    # frame: a window for the cylinder
    side(k, [(-.0740, .0200), (-.0740, .0930), (-.0600, .0940), (-.0600, .0400), (-.0150, .0400), (-.0150, .0260), (-.0500, .0200)], .0180, BLUED, bevel=.0014)
    side(k, [(-.0610, .0826), (-.0610, .0940), (.0160, .0940), (.0200, .0900), (.0200, .0800), (-.0160, .0800), (-.0160, .0826)], .0180, BLUED, bevel=.0014)
    side(k, [(-.0165, .0930), (.0160, .0930), (.0180, .0720), (.0300, .0600), (.0380, .0460), (.0370, .0300), (.0100, .0240), (-.0165, .0240)], .0200, BLUED, bevel=.0020)
    side(k, [(-.0740, .0180), (-.0740, .0400), (.0050, .0400), (.0050, .0180), (-.0100, .0150), (-.0500, .0150)], .0180, BLUED, bevel=.0014)
    guard(k, [(-.0600, .0180), (-.0610, .0060), (-.0560, -.0030), (-.0440, -.0060), (-.0240, -.0050), (-.0120, .0020), (-.0090, .0140)], .0120, .0038, BLUED)
    k.push((-.0112, .0600, .0120))                         # thumb piece
    k.box((.0045, .0090, .0170), (0, 0, 0), BLUED, bevel=.0015)
    for i in range(5):
        k.box((.0006, .0080, .0010), (-.0023, 0, -.0060 + i * .0030), HOLE, bevel=0, fine=1)
    k.pop()
    pin(k, .0104, .0350, .0050, .0032, slot=True)
    pin(k, .0104, .0700, .0060, .0024, slot=True)
    pin(k, .0094, .0320, -.0360, .0028, slot=True)
    side(k, [(-.0100, .0280), (-.0080, .0620), (.0120, .0640), (.0260, .0480), (.0200, .0300)], .0008, BLUED.shade(.8), .0102, 0, fine=1)
    k.box((.0100, .0014, .0700), (0, .0944, -.0260), MATTE, bevel=.0002)
    for i in range(16):
        k.box((.0100, .0004, .0010), (0, .0952, -.0580 + i * .0044), HOLE, bevel=0, fine=1)
    word(k, "TILLICUM SIX", .0050, .0102, .0290, -.0480, fine=2, font=HEAVY)
    word(k, ".357", .0045, -.0102, .0290, -.0480)
    k.cyl(.0050, .0500, (0, .0480, -.0350), STEEL, (90, 0, 0), sides=10, fine=2)
    # the grip frame and its wood
    side(k, SIX_GRIP, .0120, BLUED, bevel=.0010)


def six_grip(k, m, fat, many):
    p = [(z + .0025 * (1 if z > .03 else -1), y) for z, y in SIX_GRIP[1:-1]]
    side(k, p, .0300 * fat, m, bevel=.0075)
    if many:
        checker(k, [(.0100, -.0050), (.0330, -.0020), (.0590, -.0600), (.0260, -.0620)], .0150 * fat, .0040, m)
    else:
        for i in range(7):
            q = -.012 - i * .0085
            for s in (-1, 1):
                k.box((.0010, .0022, .0300), (s * .0150 * fat, q, .0200 - q * .45), HOLE, (-14, 0, 0), bevel=0)
        for i in range(3):                                    # room for the fingers
            k.push((0, -.014 - i * .0180, .0040 + i * .0075), (0, 0, 90))
            k.cyl(.0105, .0310 * fat, (0, 0, 0), m, sides=14, bevel=.003)
            k.pop()
    for s in (-1, 1):
        pin(k, s * .0152 * fat, -.0200, .0310, .0034, STEEL, slot=True)
    if many:
        for s in (-1, 1):
            k.cyl(.0065, .0010, (s * .0152 * fat, .0060, .0240), BRASS, (0, 0, 90), sides=18, bevel=.0003)
            word(k, "T", .0085, s * (.0152 * fat + .0008), .0060, .0240, HOLE, 1, HEAVY)


@g_("six_wood")
def six_wood(k, n):
    six_grip(k, WALNUT, 1.04, True)


@g_("six_rubber")
def six_rubber(k, n):
    six_grip(k, RUB, 1.16, False)


@g_("tillicum_six__cylinder")
def six_cylinder(k, n):
    y, r = .0620, .01925
    c = 6
    # its section: six flutes, six chambers behind them
    pts = []
    m = (72, 36, 18)[k.lod]
    for i in range(m):
        a = TAU * i / m
        d = abs(((a / TAU * c) % 1) - .5) * 2                 # 1 halfway between two chambers
        pts.append((math.sin(a) * (r - .0030 * max(d - .45, 0) / .55), y + math.cos(a) * (r - .0030 * max(d - .45, 0) / .55)))
    end(k, pts, -.0580, -.0330, BLUED, .0008)
    out(k, (0, y, -.0180), [(0, 0), (r, 0), (r, .0150)], BLUED, 36)
    for i in range(c):
        a = TAU * i / c
        x, q = math.sin(a) * .0117, y + math.cos(a) * .0117
        k.cyl(.0062, .0006, (x, q, -.0178), BRASS, (90, 0, 0), sides=14, bevel=.0002, fine=0)
        k.cyl(.0022, .0004, (x, q, -.0174), STEEL, (90, 0, 0), sides=8, bevel=0, fine=1)
        k.cyl(.0050, .0006, (x, q, -.0581), HOLE, (90, 0, 0), sides=12, bevel=0)
        b = a + TAU / 12
        k.box((.0030, .0010, .0040), (math.sin(b) * r, y + math.cos(b) * r, -.0230), HOLE, (0, 0, -math.degrees(b)), bevel=0, fine=1)
    k.cyl(.0055, .0030, (0, y, -.0590), STEEL, (90, 0, 0), sides=12)


@g_("tillicum_six__hammer")
def six_hammer(k, n):
    side(k, [(.0120, .0780), (.0180, .0950), (.0250, .1020), (.0350, .1035), (.0355, .1010), (.0290, .0960), (.0270, .0880), (.0280, .0780)], .0080, BLUED, bevel=.0010)
    k.push((0, .1026, .0310), (8, 0, 0))
    k.box((.0110, .0024, .0100), (0, 0, 0), BLUED, bevel=.0008)
    for i in range(5):
        k.box((.0100, .0006, .0008), (0, .0014, -.0035 + i * .0018), HOLE, bevel=0, fine=1)
    k.pop()


@g_("tillicum_six__trigger")
def six_trigger(k, n):
    trigger(k, -.0250, .0240, .0000, BLUED, .0070)


def six_barrel(long):
    def f(k, n):
        barrel(k, (0, 0, 0), long, .0095, .0052, BLUED)
        # a rib on top with holes under it, a lug below for the rod
        side(k, [(0, .0085), (0, .0175), (-long + .003, .0175), (-long, .0140), (-long, .0085)], .0080, BLUED, bevel=.0008)
        for i in range(max(int(long / .022) - 1, 1)):
            for s in (-1, 1):
                k.box((.0006, .0030, .0110), (s * .0040, .0122, -.0140 - i * .0220), HOLE, bevel=.0002, fine=2)
        for i in range(int(long / .004)):
            k.box((.0060, .0004, .0010), (0, .0177, -.004 - i * .004), HOLE, bevel=0, fine=1)
        side(k, [(0, -.0060), (0, -.0220), (-long * .88, -.0220), (-long * .92 - .002, -.0130), (-long * .92, -.0060)], .0140, BLUED, bevel=.0030)
        out(k, (0, -.0145, -.004), [(.0034, 0), (.0034, min(long * .7, .06))], STEEL, 10, 2)
        word(k, "TILLICUM", .0060, .0096, 0, -long * .5, fine=2, font=HEAVY)
        word(k, ".357 MAGNUM", .0045, -.0096, 0, -long * .5)
    return f


for _name, _long in (("six_2", .070), ("six_4", .126), ("six_8", .210)):
    g_(_name)(six_barrel(_long))


# --------------------------------------------------------------------------------------------------------- breakwater
@g_("breakwater")
def breakwater(k, n):
    side(k, [(-.1900, .0190), (-.1900, .0600), (-.1840, .0695), (.0020, .0695), (.0100, .0600), (.0100, .0260), (.0000, .0190)], .0360, BLUED, bevel=.0055)
    k.box((.0012, .0190, .0740), (.0181, .0500, -.0900), HOLE, bevel=.0005)
    k.box((.0014, .0150, .0680), (.0183, .0510, -.0900), STAINLESS, bevel=.0008)       # the bolt behind its port
    k.box((.0016, .0050, .0300), (.0186, .0560, -.0980), STEEL, bevel=.0004, fine=2)
    side(k, [(-.0880, .0220), (-.0880, .0140), (-.0720, .0110), (.0040, .0110), (.0080, .0220)], .0240, SMOOTH, bevel=.0020)
    guard(k, [(-.0700, .0140), (-.0690, -.0040), (-.0620, -.0110), (-.0440, -.0130), (-.0220, -.0110), (-.0130, -.0030), (-.0110, .0120)], .0125, .0040, SMOOTH)
    k.cyl(.0038, .0290, (0, .0160, -.0100), STEEL, (0, 0, 90), sides=12, bevel=.0010)
    k.box((.0050, .0070, .0140), (.0130, .0160, -.0130), STEEL, bevel=.0010, fine=2)
    for z in (-.060, -.030):
        for s in (-1, 1):
            pin(k, s * .0122, .0180, z, .0026)
    k.box((.0220, .0016, .0800), (0, .0186, -.1350), STEEL, bevel=.0004)               # the lifter
    out(k, (0, .027, -.1900), [(.0115, 0), (.0115, .3600)], BLUED, 20)                 # the magazine's tube
    for z in (-.02, -.05, -.12, -.15):
        k.cyl(.0024, .0010, (0, .0697, z), HOLE, sides=8, bevel=0, fine=1)
    word(k, "BREAKWATER", .0085, -.0182, .0520, -.0950, fine=2, font=HEAVY)
    word(k, "12 GA  3 IN  CASCARA ARMS", .0036, -.0182, .0400, -.0950)


@g_("breakwater__pump")
def breakwater_pump(k, n):
    m = WALNUT
    pts = []
    c = (28, 16, 10)[k.lod]
    for i in range(c):
        a = TAU * i / c
        pts.append((math.sin(a) * .0228, .0258 + math.cos(a) * .0205))
    end(k, pts, -.4850, -.3150, m, .0040)
    for i in range(11):
        z = -.3350 - i * .0130
        rows = [(math.sin(a) * .0231, .0258 + math.cos(a) * .0208, z) for a in [TAU * j / 20 for j in range(20)]]
        k.tube(rows, .0011, WALNUT.shade(.35), 4, close=True, fine=0 if i % 2 == 0 else 1)
    out(k, (0, .027, -.4850), [(.0170, 0), (.0170, .0060), (.0120, .0060)], BLUED, 20)
    for s in (-1, 1):
        k.box((.0044, .0060, .1600), (s * .0148, .0270, -.2400), STEEL, bevel=.0008)


@g_("breakwater__trigger")
def breakwater_trigger(k, n):
    trigger(k, -.0370, .0140, -.0070, STEEL, .0070)


def bw_barrel(long):
    def f(k, n):
        out(k, (0, 0, 0), [(0, 0), (.0132, 0), (.0130, .0300), (.01125, .0900), (.01125, long - .0014), (.0100, long), (.0084, long), (.0080, long - .0008), (.0080, long - .03)], BLUED, 24)
        out(k, (0, 0, 0), [(.0080, long - .03), (0, long - .03)], HOLE, 12)
        z = -.36 if long > .4 else -long + .016
        side(k, [(z + .010, -.0440), (z + .010, -.0040), (z - .010, -.0040), (z - .010, -.0440)], .0160, BLUED, bevel=.0030)
        side(k, [(z + .010, -.0170), (z + .010, -.0060), (z - .010, -.0060), (z - .010, -.0170)], .0250, BLUED, bevel=.0040, fine=2)
        k.box((.0060, .0030, .0120), (0, .0118, -long + .0100), BLUED, bevel=.0006)
        word(k, "12 GA 2 3/4 AND 3 IN", .0040, -.0114, .0030, -.1500)
    return f


for _name, _long in (("bw_18", .53), ("bw_14", .37), ("bw_24", .67)):
    g_(_name)(bw_barrel(_long))


@g_("tube_6")
def tube_6(k, n):
    out(k, (0, 0, 0), [(.0125, 0), (.0125, .0120), (.0105, .0160), (0, .0165)], BLUED, 22)
    for i in range(16):
        a = TAU * i / 16
        k.box((.0010, .0010, .0090), (math.cos(a) * .0125, math.sin(a) * .0125, -.0060), HOLE, (0, 0, math.degrees(a)), bevel=0, fine=1)


@g_("tube_8")
def tube_8(k, n):
    out(k, (0, 0, 0), [(.0125, 0), (.0125, .0100), (.0115, .0110), (.0115, .1170), (.0125, .1180), (.0125, .1300), (.0105, .1330), (0, .1335)], BLUED, 22)
    k.box((.0280, .0500, .0120), (0, .0140, -.0900), BLUED, bevel=.0060)
    pin(k, .0142, .0140, -.0900, .0034, slot=True)


def butt(k, y0, y1, z, w=.032, thick=.014, lean=0, mat=RUB):
    """The pad against the shoulder."""
    k.push((0, (y0 + y1) / 2, z), (lean, 0, 0))
    h = (y1 - y0) / 2
    c = (10, 6, 3)[k.lod]
    o = [(math.sin(a) * w / 2, h - w / 2 + math.cos(a) * w / 2) for a in [-math.pi / 2 + math.pi * i / c for i in range(c + 1)]]
    o += [(-x, -y) for x, y in o]
    end(k, o, -thick / 2, thick / 2, mat, .0030)
    for i in range(int((y1 - y0) / .010) - 2):
        for s in (-1, 1):
            k.box((.0008, .0040, thick * .55), (s * w / 2, -h + .016 + i * .010, 0), HOLE, bevel=0, fine=1)
        k.box((w * .7, .0010, .0008), (0, -h + .016 + i * .010, thick / 2), HOLE, bevel=0, fine=1)
    k.pop()


@g_("bw_wood")
def bw_wood(k, n):
    side(k, [(.0000, .0150), (-.0040, -.0060), (.0140, -.0240), (.0380, -.0420), (.0600, -.0580), (.0820, -.0660), (.1000, -.0660), (.1500, -.0780), (.3090, -.1070), (.3090, .0050), (.1500, -.0060), (.1000, -.0080), (.0700, .0020), (.0400, .0180)], .0360, WALNUT, bevel=.0110)
    checker(k, [(.0260, -.0120), (.0700, -.0180), (.0900, -.0560), (.0620, -.0480)], .0180, .0040, WALNUT)
    butt(k, -.1075, .0055, .3160)
    k.box((.0040, .0060, .0300), (0, -.0960, .2300), STEEL, (10, 0, 0), bevel=.0010)
    k.tube([(math.cos(a) * .012 * (1 if math.sin(a) < 0 else .8), -.1080 + math.sin(a) * .010, .2300) for a in [TAU * i / 12 for i in range(12)]], .0018, STEEL, 6, close=True)


@g_("bw_synthetic")
def bw_synthetic(k, n):
    side(k, [(.0000, .0170), (-.0050, -.0020), (.0100, -.0120), (.0180, -.0440), (.0300, -.0880), (.0720, -.0880), (.0600, -.0540), (.0650, -.0350), (.0900, -.0310), (.1450, -.0480), (.2000, -.0880), (.2820, -.0960), (.2820, .0100), (.1500, .0140), (.0400, .0160)], .0350, POLY, bevel=.0090)
    checker(k, [(.0200, -.0200), (.0480, -.0200), (.0580, -.0800), (.0360, -.0800)], .0175)
    for i in range(4):
        side(k, [(.1700 + i * .024, -.0200 - i * .004), (.1820 + i * .024, -.0200 - i * .004), (.1900 + i * .022, -.0640 - i * .004), (.1800 + i * .022, -.0640 - i * .004)], .0356, HOLE, bevel=0, fine=1)
    butt(k, -.1050, .0150, .2960, .036, .028)
    side(k, [(.1300, .0140), (.2750, .0100), (.2750, .0180), (.1360, .0220)], .0260, RUB, bevel=.0040)


@g_("bw_birdhead")
def bw_birdhead(k, n):
    side(k, [(.0000, .0160), (-.0050, -.0060), (.0140, -.0260), (.0400, -.0500), (.0620, -.0760), (.0800, -.0940), (.1010, -.1000), (.1200, -.0900), (.1260, -.0700), (.1160, -.0480), (.0900, -.0250), (.0600, -.0040), (.0300, .0130)], .0350, WALNUT, bevel=.0110)
    checker(k, [(.0260, -.0140), (.0560, -.0160), (.1000, -.0600), (.0800, -.0760)], .0175, .0040, WALNUT)
    k.cyl(.0045, .0020, (0, -.0940, .1080), BRASS, (30, 0, 0), sides=14, fine=1)


# --------------------------------------------------------------------------------------------------------------- wasp
@g_("wasp")
def wasp(k, n):
    side(k, [(-.0110, .0160), (-.0140, .0000), (-.0100, -.0200), (-.0040, -.0420), (.0060, -.0760), (.0520, -.0790), (.0420, -.0420), (.0350, -.0100), (.0360, .0120), (.0420, .0200), (.0200, .0280)], .0290, POLY, bevel=.0070)
    checker(k, [(-.0050, .0020), (.0300, .0000), (.0450, -.0700), (.0120, -.0700)], .0145)
    # stamped steel on top, polymer below
    end(k, [(-.0150, .0430), (.0150, .0430), (.0190, .0480), (.0190, .0840), (.0140, .0920), (-.0140, .0920), (-.0190, .0840), (-.0190, .0480)], -.1925, .0425, GUNMETAL, .0010)
    side(k, [(-.1300, .0430), (.0300, .0430), (.0400, .0300), (.0350, .0120), (-.0100, .0100), (-.0800, .0120), (-.0880, -.0040), (-.1400, -.0040), (-.1430, .0100), (-.1430, .0430)], .0320, SMOOTH, bevel=.0030)
    rail(k, .0985, -.1700, .0400)
    for z in (-.170, .020):
        for s in (-1, 1):
            pin(k, s * .0193, .0560, z, .0036, slot=True)
    for s in (-1, 1):
        for i in range(3):                                     # pressed into the sheet
            k.box((.0008, .0050, .0420), (s * .0191, .0560, -.1430 + i * .0560), GUNMETAL.shade(.6), bevel=.0003, fine=1)
        pin(k, s * .0162, .0300, .0080, .0030)
        pin(k, s * .0162, .0300, -.0500, .0030)
        for i in range(4):
            k.box((.0008, .0220, .0040), (s * .0162, .0200, -.0980 - i * .0100), HOLE, bevel=.0002, fine=1)
    k.box((.0012, .0180, .0480), (.0191, .0740, -.0700), HOLE, bevel=.0004)
    side(k, [(-.0100, .0320), (.0080, .0300), (.0080, .0240), (-.0060, .0230)], .0040, STEEL, -.0180, .0010)          # its switch
    for i, c in enumerate(("e8e8e4", "d83a20", "d83a20")):
        k.cyl(.0014, .0004, (-.0163, .0360, .0060 - i * .0080), PAINT.of(c), (0, 0, 90), sides=8, bevel=0, fine=1)
    guard(k, [(-.0830, .0120), (-.0840, -.0060), (-.0770, -.0170), (-.0600, -.0210), (-.0330, -.0200), (-.0160, -.0100), (-.0110, .0040)], .0120, .0042, SMOOTH)
    # the hand guard
    end(k, [(-.0130, .0330), (.0130, .0330), (.0215, .0430), (.0215, .0720), (.0150, .0880), (-.0150, .0880), (-.0215, .0720), (-.0215, .0430)], -.3100, -.1925, SMOOTH, .0020)
    rail(k, .0985, -.3050, -.1900)
    k.box((.0160, .0060, .1150), (0, .0900, -.2480), SMOOTH, bevel=.0010)
    for i in range(5):
        for s in (-1, 1):
            k.box((.0010, .0110, .0130), (s * .0214, .0620, -.2100 - i * .0200), HOLE, bevel=.0004)
            k.box((.0010, .0060, .0130), (s * .0190, .0800, -.2100 - i * .0200), HOLE, (0, 0, s * 22), bevel=.0003, fine=1)
    for s in (-1, 1):
        side(k, [(-.3050, .0560), (-.2000, .0560), (-.2000, .0440), (-.3050, .0440)], .0030, SMOOTH, s * .0220, .0010)
    barrel(k, (0, .0620, -.3000), .0110, .0100, .0060, STEEL)
    side(k, [(-.1290, .0890), (-.1290, .0790), (-.0400, .0790), (-.0400, .0890)], .0008, HOLE, -.0191, 0, fine=2)       # what the handle runs in
    word(k, "WASP", .0100, -.0193, .0680, -.0300, fine=2, font=HEAVY)
    word(k, "9 MM  GREEN RIVER TOOL AND DIE", .0030, -.0193, .0510, -.0560)


@g_("wasp__bolt")
def wasp_bolt(k, n):
    k.box((.0014, .0150, .0440), (.0196, .0740, -.0700), STAINLESS, bevel=.0005)
    k.box((.0016, .0040, .0160), (.0199, .0770, -.0820), STEEL, bevel=.0004, fine=1)


@g_("wasp__trigger")
def wasp_trigger(k, n):
    trigger(k, -.0370, .0140, -.0110, SMOOTH, .0070)


@g_("wasp__charge")
def wasp_charge(k, n):
    out(k, (-.0220, .0840, -.1400), [(.0032, 0), (.0032, .0010)], STEEL, 8)
    k.push((-.0190, .0840, -.1400), (0, 0, 90))
    k.lathe([(.0036, 0), (.0036, .0080), (.0062, .0100), (.0066, .0180), (.0050, .0215), (0, .0220)], (0, 0, 0), STEEL, sides=16)
    for i in range(3):
        k.lathe([(.0066, .0116 + i * .0024), (.0070, .0122 + i * .0024), (.0066, .0128 + i * .0024)], (0, 0, 0), HOLE, sides=14, fine=1)
    k.pop()


def wasp_barrel(long):
    def f(k, n):
        barrel(k, (0, 0, .010), long + .010, .0085, .0048, GUNMETAL)
        if long > .02:
            out(k, (0, 0, -long + .013), [(.0093, 0), (.0093, .0110), (.0085, .0118)], STEEL, 20)
            for i in range(5):
                out(k, (0, 0, -long + .0115 - i * .0018), [(.0093, 0), (.0096, .0005), (.0093, .0010)], STEEL.shade(.6), 18, 1)
        if long > .1:
            out(k, (0, 0, 0), [(.0105, 0), (.0105, .0470), (.0085, .0500)], GUNMETAL, 22)
    return f


for _name, _long in (("wasp_std", .030), ("wasp_short", .008), ("wasp_long", .230)):
    g_(_name)(wasp_barrel(_long))


@g_("wasp_folder")
def wasp_folder(k, n):
    k.box((.0340, .0300, .0200), (0, .0100, .0080), SMOOTH, bevel=.0030)
    k.cyl(.0060, .0330, (-.0150, .0100, .0140), STEEL, sides=14, bevel=.0010)
    for s in (-1, 1):
        k.tube([(s * .0140, .0120, .0140), (s * .0140, .0120, .1700), (s * .0140, .0080, .1900), (s * .0135, -.0100, .2000)], .0044, GUNMETAL, 10)
        k.tube([(s * .0140, .0120, .1300), (s * .0135, -.0300, .1800), (s * .0130, -.0640, .2000)], .0036, GUNMETAL, 8)
    k.box((.0240, .0050, .0600), (0, .0160, .1150), SMOOTH, bevel=.0020)
    butt(k, -.0800, .0300, .2050)


@g_("wasp_fixed")
def wasp_fixed(k, n):
    side(k, [(.0000, .0280), (.0000, -.0200), (.0400, -.0220), (.0900, -.0420), (.1500, -.0650), (.2130, -.0760), (.2130, .0260), (.0600, .0290)], .0320, POLY, bevel=.0080)
    side(k, [(.1000, .0060), (.1000, -.0220), (.1600, -.0440), (.1860, -.0440), (.1860, .0060)], .0326, HOLE, bevel=0)
    butt(k, -.0880, .0320, .2200)
    for s in (-1, 1):
        k.cyl(.0070, .0020, (s * .0160, .0140, .0300), STEEL, (0, 0, 90), sides=16, bevel=.0005)


@g_("wasp_bare")
def wasp_bare(k, n):
    k.box((.0340, .0450, .0100), (0, .0060, .0050), SMOOTH, bevel=.0035)
    k.tube([(math.cos(a) * .0085, -.0100 + math.sin(a) * .0085, .0130) for a in [TAU * i / 16 for i in range(16)]], .0016, STEEL, 6, close=True)


def curved_mag(k, w, d, h, bend, lean, mat, ribs, foot, window=None, clear=True):
    """Down from y .022, leaning and bending forward. Returns nothing; the foot is `foot` bigger."""
    many = (8, 4, 2)[k.lod]
    a, y, z = lean, .0220, 0.0
    c = [(y, z, a)]
    for i in range(many):
        a += bend / many
        y -= math.cos(math.radians(a)) * h / many
        z -= math.sin(math.radians(a)) * h / many
        c.append((y, z, a))
    front = [(z_ - d / 2 * math.cos(math.radians(a_)), y_ + d / 2 * math.sin(math.radians(a_))) for y_, z_, a_ in c]
    back_ = [(z_ + d / 2 * math.cos(math.radians(a_)), y_ - d / 2 * math.sin(math.radians(a_))) for y_, z_, a_ in c]
    side(k, front + back_[::-1], w, mat, bevel=.0022)
    for q in ribs:                                         # long ribs pressed into its sides
        line = [(z_ + d * q * math.cos(math.radians(a_)), y_ - d * q * math.sin(math.radians(a_))) for y_, z_, a_ in c[1:]]
        for s in (-1, 1):
            k.tube([(s * w / 2, y_, z_) for z_, y_ in line], .0014, mat, 5, fine=2)
    y, z, a = c[-1]
    k.push((0, y, z), (a, 0, 0))
    k.box((w + foot, .0085, d + foot * 1.5), (0, .0010, 0), SMOOTH, bevel=.0020)
    k.pop()
    if window:
        for y_, z_, a_ in c[2:-1]:
            for s in (-1, 1):
                k.box((.0008, .0060, .0050), (s * w / 2, y_, z_), BRASS, (a_, 0, 0), bevel=.0003, fine=1)
    k.push((0, .0220, 0), (lean, 0, 0))
    for i in range(2):
        shell(k, .0100, .0010 - i * .0065, (-.0030, .0030)[i], w * .19, d * .55)
    k.pop()


@g_("wasp_20__mag")
def wasp_20(k, n):
    curved_mag(k, .0220, .0340, .1050, 5, 3, GUNMETAL, (-.2, .2), .0040, True)


@g_("wasp_30__mag")
def wasp_30(k, n):
    curved_mag(k, .0220, .0340, .1930, 13, 2, GUNMETAL, (-.2, .2), .0040, True)


def drum(k, r, w, y, neck, d, mat):
    side(k, [(-d / 2, .0220), (-d / 2, y + r * .6), (d / 2, y + r * .6), (d / 2, .0220)], neck, mat, bevel=.0020)
    k.push((0, y, 0))
    k.lathe([(0, -w / 2), (r * .90, -w / 2), (r, -w / 2 + .004), (r, w / 2 - .004), (r * .90, w / 2), (0, w / 2)], (0, 0, 0), mat, (90, 0, 0), 34)
    for s in (-1, 1):
        k.cyl(r * .50, .003, (0, 0, s * (w / 2 + .0010)), GUNMETAL, (90, 0, 0), sides=28, bevel=.0008)
        k.cyl(r * .10, .004, (0, 0, s * (w / 2 + .0020)), STEEL, (90, 0, 0), sides=12, bevel=.0006, fine=2)
        for i in range(12):
            a = TAU * i / 12
            k.box((r * .30, .0040, .0020), (math.cos(a) * r * .74, math.sin(a) * r * .74, s * w / 2), mat, (0, 0, math.degrees(a)), bevel=.0006, fine=1)
    for i in range(20):
        a = TAU * i / 20
        k.box((.0020, .0050, w * .7), (math.cos(a) * r, math.sin(a) * r, 0), mat, (0, 0, math.degrees(a)), bevel=.0005, fine=1)
    k.pop()
    shell(k, .0100, .0230, -.0030, neck * .19, d * .5)


@g_("wasp_50__mag")
def wasp_50(k, n):
    drum(k, .0450, .0500, -.0720, .0220, .0340, SMOOTH)


# --------------------------------------------------------------------------------------------------------- foundry 15
@g_("foundry_15")
def foundry_15(k, n):
    side(k, [(-.0060, .0100), (-.0090, -.0060), (.0040, -.0180), (.0050, -.0280), (.0090, -.0340), (.0180, -.0560), (.0260, -.0800), (.0660, -.0720), (.0560, -.0500), (.0420, -.0180), (.0320, .0000), (.0380, .0100)], .0280, POLY, bevel=.0065)
    checker(k, [(.0080, -.0100), (.0280, -.0080), (.0560, -.0680), (.0300, -.0720)], .0140)
    # lower
    side(k, [(-.1640, .0420), (.0340, .0420), (.0390, .0300), (.0380, .0080), (.0200, .0040), (-.0850, .0040), (-.0900, -.0100), (-.1580, -.0160), (-.1620, .0000), (-.1660, .0100)], .0300, GUNMETAL, bevel=.0020)
    side(k, [(-.1620, .0340), (-.0920, .0340), (-.0920, -.0100), (-.1580, -.0160), (-.1600, -.0100)], .0335, GUNMETAL, bevel=.0030)
    for s in (-1, 1):
        for i in range(4):
            side(k, [(-.1540 + i * .0160, -.0080), (-.1500 + i * .0160, -.0080), (-.1500 + i * .0160, .0180), (-.1540 + i * .0160, .0180)], .0010, GUNMETAL.shade(.55), s * .0166, 0, fine=1) if s > 0 else None
        pin(k, s * .0154, .0330, -.1500, .0034)
        pin(k, s * .0154, .0330, .0230, .0034)
        pin(k, s * .0153, .0160, -.0400, .0022)
        pin(k, s * .0153, .0220, -.0200, .0022)
    # upper
    end(k, [(-.0120, .0410), (.0120, .0410), (.0170, .0480), (.0170, .0740), (.0120, .0830), (-.0120, .0830), (-.0170, .0740), (-.0170, .0480)], -.1750, .0250, GUNMETAL, .0012)
    k.box((.0010, .0180, .0560), (.0170, .0660, -.0880), HOLE, bevel=.0004)
    k.push((.0176, .0560, -.0880), (0, 0, -68))              # the dust cover, down
    k.box((.0012, .0170, .0540), (.0010, -.0075, 0), GUNMETAL, bevel=.0004)
    k.pop()
    side(k, [(-.0580, .0760), (-.0420, .0760), (-.0540, .0560), (-.0580, .0560)], .0060, GUNMETAL, .0185, .0020)          # deflector
    k.push((.0170, .0740, -.0260), (0, 0, -90))               # forward assist
    k.lathe([(.0065, -.002), (.0065, .0030), (.0050, .0040), (.0050, .0080), (0, .0085)], (0, 0, 0), GUNMETAL, sides=16)
    k.pop()
    rail(k, .0915, -.4200, .0220)
    k.box((.0160, .0050, .1950), (0, .0835, -.0750), GUNMETAL, bevel=.0010)
    k.cyl(.0060, .0040, (.0172, .0170, -.0790), GUNMETAL, (0, 0, 90), sides=14, bevel=.0010)                 # magazine catch
    side(k, [(-.0960, .0300), (-.0840, .0300), (-.0820, .0200), (-.0840, .0130), (-.0940, .0130)], .0040, GUNMETAL, -.0172, .0010)
    for i in range(4):
        k.box((.0006, .0010, .0080), (-.0194, .0160 + i * .0030, -.0890), HOLE, bevel=0, fine=1)
    k.push((-.0168, .0180, -.0040), (-20, 0, 0))              # safety
    k.cyl(.0050, .0036, (0, 0, 0), GUNMETAL, (0, 0, 90), sides=14, bevel=.0006)
    k.box((.0036, .0050, .0170), (-.0010, 0, .0060), GUNMETAL, bevel=.0012)
    k.pop()
    word(k, "SAFE", .0026, -.0152, .0280, .0050)
    word(k, "FIRE", .0026, -.0152, .0170, -.0170)
    word(k, "FOUNDRY 15", .0072, -.0170, .0150, -.1260, fine=2, font=HEAVY)
    word(k, "CAL 5.56  TALLOW FLATS, CASCARA", .0024, -.0170, .0070, -.1260)
    word(k, "F15 00417", .0036, -.0152, .0100, -.0500)
    guard(k, [(-.0880, .0060), (-.0850, -.0120), (-.0780, -.0220), (-.0600, -.0240), (-.0330, -.0240), (-.0150, -.0150), (-.0080, -.0060)], .0120, .0036, GUNMETAL)
    # the hand guard: a long eight-sided tube, slots all round
    out8 = [(-.0100, .0370), (.0100, .0370), (.0220, .0490), (.0220, .0750), (.0125, .0850), (-.0125, .0850), (-.0220, .0750), (-.0220, .0490)]
    end(k, out8, -.4200, -.1750, MATTE, .0016)
    for i in range(6):
        z = -.2000 - i * .0400
        for s in (-1, 1):
            k.box((.0010, .0085, .0290), (s * .0220, .0620, z), HOLE, bevel=.0004)
            k.box((.0010, .0070, .0290), (s * .0161, .0427, z), HOLE, (0, 0, s * -45), bevel=.0004, fine=2)
            k.box((.0010, .0060, .0290), (s * .0175, .0803, z), HOLE, (0, 0, s * 46), bevel=.0004, fine=2)
        k.box((.0080, .0010, .0290), (0, .0370, z), HOLE, bevel=.0004)
    for s in (-1, 1):
        for z in (-.182, -.190):
            pin(k, s * .0222, .0560, z, .0022, HOLE)
    # behind: the buffer's tube, with its nut
    out(k, (0, .0620, .1895), [(0, 0), (.0135, 0), (.0145, .0010), (.0145, .1600)], GUNMETAL, 26)
    out(k, (0, .0620, .0420), [(.0145, 0), (.0190, .0004), (.0190, .0080), (.0145, .0084)], GUNMETAL, 26)
    k.box((.0340, .0500, .0040), (0, .0560, .0310), GUNMETAL, bevel=.0010)
    for i in range(6):
        k.cyl(.0030, .0006, (0, .0476, .0900 + i * .0150), HOLE, sides=10, bevel=0, fine=1)
    barrel(k, (0, .0620, -.4100), .0090, .0125, .0083, MATTE)


@g_("foundry_15__bolt")
def foundry_bolt(k, n):
    k.box((.0014, .0130, .0500), (.0174, .0660, -.0880), STAINLESS, bevel=.0005)
    for i in range(4):
        k.box((.0006, .0080, .0014), (.0183, .0650, -.0780 + i * .0030), HOLE, bevel=0, fine=1)
    k.cyl(.0024, .0010, (.0182, .0680, -.1040), HOLE, (0, 0, 90), sides=10, bevel=0, fine=1)
    k.cyl(.0024, .0010, (.0182, .0680, -.0960), HOLE, (0, 0, 90), sides=10, bevel=0, fine=1)


@g_("foundry_15__charge")
def foundry_charge(k, n):
    k.box((.0150, .0070, .0550), (0, .0835, .0060), GUNMETAL, bevel=.0010)
    side(k, [(.0230, .0800), (.0230, .0875), (.0360, .0870), (.0370, .0800)], .0460, GUNMETAL, bevel=.0020)
    for s in (-1, 1):
        for i in range(4):
            k.box((.0010, .0060, .0010), (s * (.0120 + i * .0026), .0836, .0370), HOLE, bevel=0, fine=1)
    side(k, [(.0200, .0800), (.0200, .0870), (.0310, .0870), (.0310, .0800)], .0060, GUNMETAL, -.0260, .0010)


@g_("foundry_15__trigger")
def foundry_trigger(k, n):
    trigger(k, -.0370, .0060, -.0180, GUNMETAL, .0066)


def f15_barrel(long, r, gas):
    def f(k, n):
        out(k, (0, 0, .010), [(0, 0), (r, 0), (r, long * .55 + .010), (r * .92, long * .58 + .010), (r * .92, long + .0088), (r * .80, long + .010), (.0040, long + .010), (.0034, long + .009), (.0034, long - .010)], GUNMETAL, 22)
        out(k, (0, 0, .010), [(.0034, long - .010), (0, long - .010)], HOLE, 10)
        if gas:
            side(k, [(-.0020, .0070), (-.0030, .0180), (-.0200, .0180), (-.0220, .0070), (-.0220, -.0080), (-.0020, -.0080)], .0190, GUNMETAL, bevel=.0040)
            for z in (-.007, -.017):
                pin(k, .0096, -.0040, z, .0020, HOLE)
        word(k, "5.56  1/7", .0034, -r - .0002, .0010, -long * .4) if long > .05 else None
    return f


for _name, _long, _r, _g in (("f15_14", .105, .00825, True), ("f15_10", .012, .00825, False), ("f15_20", .245, .00925, True)):
    g_(_name)(f15_barrel(_long, _r, _g))


@g_("f15_slider")
def f15_slider(k, n):
    out(k, (0, 0, .1040), [(.0145, 0), (.0190, 0), (.0190, .0940), (.0175, .0980), (.0147, .0980)], POLY, 24)
    side(k, [(.0150, -.0120), (.0250, -.0240), (.0700, -.0380), (.0880, -.0920), (.1060, -.0920), (.1060, .0180), (.0800, .0120), (.0200, .0060)], .0240, POLY, bevel=.0040)
    side(k, [(.0560, -.0420), (.0800, -.0480), (.0860, -.0740), (.0800, -.0740)], .0246, HOLE, bevel=0)
    k.box((.0100, .0060, .0360), (0, -.0230, .0420), GUNMETAL, (18, 0, 0), bevel=.0014)
    butt(k, -.0930, .0320, .1120)
    for s in (-1, 1):
        k.cyl(.0060, .0016, (s * .0122, -.0100, .0860), STEEL, (0, 0, 90), sides=14, bevel=.0004)
        for i in range(4):
            k.box((.0008, .0020, .0600), (s * .0188, .0020 - i * .0036, .0500), HOLE, bevel=0, fine=1)


@g_("f15_fixed")
def f15_fixed(k, n):
    side(k, [(-.0050, .0190), (-.0050, -.0250), (.0500, -.0300), (.1000, -.0600), (.1680, -.0860), (.1680, .0230), (.0800, .0210)], .0340, POLY, bevel=.0100)
    for i in range(9):
        for s in (-1, 1):
            k.box((.0008, .0500 + i * .0020, .0016), (s * .0170, -.0200 - i * .0020, .0900 + i * .0080), HOLE, bevel=0, fine=1)
    butt(k, -.1000, .0300, .1750)
    k.box((.0060, .0060, .0300), (0, -.0740, .1300), STEEL, (18, 0, 0), bevel=.0012)


@g_("f15_skeleton")
def f15_skeleton(k, n):
    out(k, (0, 0, .0300), [(.0147, 0), (.0190, 0), (.0190, .0280), (.0147, .0280)], GUNMETAL, 24)
    side(k, [(.0050, .0060), (.0050, .0200), (.1230, .0200), (.1230, -.0880), (.1130, -.0880), (.1000, -.0700), (.0200, -.0200), (.0200, -.0060), (.0300, -.0060), (.1060, -.0560), (.1120, -.0480), (.1120, .0020), (.1080, .0060)], .0160, GUNMETAL, bevel=.0024)
    for i in range(3):
        for s in (-1, 1):
            k.cyl(.0040, .0008, (s * .0080, .0130, .0420 + i * .0220), HOLE, (0, 0, 90), sides=14, bevel=0, fine=2)
    butt(k, -.0900, .0300, .1300)


@g_("f15_20r__mag")
def f15_20r(k, n):
    curved_mag(k, .0235, .0600, .0940, 6, 4, SMOOTH, (-.32, -.1, .12, .34), .0040, False)


@g_("f15_30__mag")
def f15_30(k, n):
    curved_mag(k, .0235, .0600, .1520, 17, 1, SMOOTH, (-.32, -.1, .12, .34), .0040, True)


@g_("f15_60__mag")
def f15_60(k, n):
    drum(k, .0525, .0500, -.0800, .0235, .0600, SMOOTH)


# --------------------------------------------------------------------------------------------------------- timberline
@g_("timberline")
def timberline(k, n):
    out(k, (0, .0520, .0400), [(0, 0), (.0110, 0), (.0170, .0010), (.0170, .1980), (.0150, .2000), (0, .2000)], BLUED, 28)
    side(k, [(.0400, .0380), (.0400, .0520), (-.1600, .0520), (-.1600, .0380)], .0300, BLUED, bevel=.0020)
    side(k, [(.0400, .0580), (.0700, .0500), (.0740, .0400), (.0600, .0350), (.0300, .0350)], .0170, BLUED, bevel=.0040)
    k.box((.0010, .0150, .0740), (.0166, .0560, -.0600), HOLE, bevel=.0004)
    k.cyl(.0072, .0700, (.0090, .0530, -.0600), STAINLESS, (90, 0, 0), sides=14)
    k.box((.0160, .0060, .1900), (0, .0690, -.0650), BLUED, bevel=.0008)
    rail(k, .0770, -.1600, .0300)
    for z in (-.150, -.120, 0, .020):
        k.cyl(.0026, .0008, (0, .0746, z), HOLE, sides=10, bevel=0, fine=1)
    side(k, [(.0480, .0600), (.0580, .0600), (.0640, .0560), (.0620, .0530), (.0480, .0540)], .0050, BLUED, .0110, .0010)          # safety, on the right
    k.cyl(.0014, .0004, (.0120, .0520, .0620), PAINT.of("d83a20"), (0, 0, 90), sides=8, bevel=0, fine=1)
    guard(k, [(-.0500, .0160), (-.0510, .0000), (-.0450, -.0100), (-.0330, -.0135), (-.0130, -.0130), (-.0020, -.0070), (.0040, .0040), (.0060, .0150)], .0120, .0034, BLUED)
    word(k, "TIMBERLINE", .0080, -.0172, .0550, -.0500, fine=2, font=HEAVY)
    word(k, ".308  RIDGELINE RIFLE WORKS", .0032, -.0171, .0460, -.0500)


@g_("timberline__bolt")
def timberline_bolt(k, n):
    out(k, (0, .0520, .0850), [(0, 0), (.0070, 0), (.0100, .0030), (.0100, .0200), (.0078, .0230), (.0078, .0560)], STAINLESS, 20)
    for i in range(6):
        out(k, (0, .0520, .0790 - i * .0024), [(.0100, 0), (.0104, .0005), (.0100, .0010)], HOLE, 18, 1)
    k.tube([(.0060, .0500, .0520), (.0250, .0450, .0530), (.0480, .0380, .0540), (.0600, .0340, .0560)], [.0052, .0042, .0036, .0040], STAINLESS, 10)
    k.ball(.0092, (.0630, .0330, .0560), STAINLESS, 18)
    k.lathe([(.0093, -.0014), (.0096, 0), (.0093, .0014)], (.0630, .0330, .0560), HOLE, (0, 0, 70), 16, fine=1)


@g_("timberline__trigger")
def timberline_trigger(k, n):
    trigger(k, -.0170, .0150, -.0070, STEEL, .0070)


def tl_barrel(long, r0, r1, knock, flutes=False):
    def f(k, n):
        out(k, (0, 0, .004), [(0, 0), (r0, 0), (r0, knock * .55), (r0 * .92, knock * .8), (r1 * 1.08, knock * 1.5), (r1, long * .7), (r1, long + .0028), (r1 - .0010, long + .004), (.0048, long + .004), (.0042, long + .003), (.0042, long - .018)], BLUED if not flutes else STAINLESS.shade(.6), 26)
        out(k, (0, 0, .004), [(.0042, long - .018), (0, long - .018)], HOLE, 10)
        if flutes:
            for i in range(6):
                a = TAU * i / 6
                k.box((.0050, .0008, long * .52), (math.sin(a) * r1 * 1.01, math.cos(a) * r1 * 1.01, -long * .62), HOLE, (0, 0, -math.degrees(a)), bevel=.0003)
        word(k, "308 WIN", .0038, -r0 * .96 - .0002, .0010, -knock * .25)
    return f


for _name, _long, _r0, _r1, _k, _fl in (("tl_24", .62, .0130, .0095, .09, False), ("tl_16", .45, .0130, .0105, .09, False), ("tl_28", .72, .0150, .0125, .12, True)):
    g_(_name)(tl_barrel(_long, _r0, _r1, _k, _fl))


@g_("tl_walnut")
def tl_walnut(k, n):
    m = WALNUT
    side(k, [(-.4300, .0060), (-.4280, -.0180), (-.4000, -.0300), (-.1500, -.0365), (-.0560, -.0365), (-.0520, -.0160), (.0100, -.0160), (.0160, -.0400), (.0400, -.0560), (.0700, -.0720), (.1000, -.0720), (.1400, -.0740), (.3050, -.0930), (.3050, .0170), (.2000, .0140), (.1300, .0060), (.0900, -.0100), (.0600, .0010), (.0400, .0080)], .0380, m, bevel=.0120)
    checker(k, [(.0260, -.0240), (.0660, -.0200), (.0960, -.0600), (.0640, -.0600)], .0190, .0038, m)
    checker(k, [(-.3600, -.0100), (-.2000, -.0060), (-.2100, -.0260), (-.3500, -.0230)], .0190, .0038, m)
    side(k, [(-.4310, .0062), (-.4290, -.0184), (-.4050, -.0290), (-.4030, .0062)], .0386, Mat("wood", "2a1610"), bevel=.0120, fine=2)
    butt(k, -.0940, .0190, .3120)
    for z, y in ((-.3850, -.0350), (.2400, -.0900)):
        k.cyl(.0030, .0060, (0, y + .001, z), STEEL, sides=8)
        k.tube([(math.cos(a) * .0130, y - .0090 + math.sin(a) * .0070, z) for a in [TAU * i / 14 for i in range(14)]], .0016, STEEL, 6, close=True)


@g_("tl_chassis")
def tl_chassis(k, n):
    end(k, [(-.0130, -.0410), (.0130, -.0410), (.0215, -.0300), (.0215, -.0040), (.0170, .0090), (-.0170, .0090), (-.0215, -.0040), (-.0215, -.0300)], -.3950, -.1250, MATTE, .0020)
    side(k, [(-.1260, .0110), (-.1260, -.0390), (-.0560, -.0390), (-.0500, -.0200), (.0060, -.0200), (.0200, -.0300), (.0500, -.0260), (.0500, .0110)], .0400, GUNMETAL, bevel=.0030)
    side(k, [(.0060, -.0240), (.0060, -.0400), (.0130, -.0660), (.0230, -.1230), (.0660, -.1180), (.0560, -.0700), (.0480, -.0300)], .0290, POLY, bevel=.0070)
    checker(k, [(.0140, -.0460), (.0440, -.0400), (.0600, -.1120), (.0290, -.1140)], .0145)
    side(k, [(.0450, .0130), (.0450, -.0170), (.2150, -.0170), (.2150, .0130)], .0220, GUNMETAL, bevel=.0020)
    for i in range(5):
        for s in (-1, 1):
            k.cyl(.0050, .0008, (s * .0111, -.0020, .0750 + i * .0250), HOLE, (0, 0, 90), sides=16, bevel=0, fine=1)
    side(k, [(.1200, .0100), (.1200, .0270), (.1300, .0330), (.2150, .0330), (.2200, .0100)], .0360, POLY, bevel=.0090)
    side(k, [(.2050, .0200), (.2050, -.0780), (.2600, -.0900), (.2600, .0320), (.2250, .0320)], .0300, POLY, bevel=.0060)
    k.cyl(.0110, .0340, (0, .0000, .1500), STEEL, (0, 0, 90), sides=18, bevel=.0010)
    k.cyl(.0100, .0050, (0, -.0880, .2300), RUB, sides=14, bevel=.0010)
    for i in range(6):
        z = -.1550 - i * .0380
        for s in (-1, 1):
            k.box((.0010, .0100, .0270), (s * .0215, -.0140, z), HOLE, bevel=.0004)
        k.box((.0080, .0010, .0270), (0, -.0410, z), HOLE, bevel=.0004, fine=2)
    butt(k, -.0950, .0350, .2680)
    word(k, "RIDGELINE", .0090, -.0202, -.0060, -.0600, fine=2, font=HEAVY)


@g_("tl_5__mag")
def tl_5(k, n):
    k.box((.0290, .0300, .0850), (0, -.0150, 0), BLUED, bevel=.0030)
    k.box((.0300, .0040, .0880), (0, -.0300, 0), BLUED, bevel=.0014)
    shell(k, .0300, .0030, -.0050, .0058, .0480)


@g_("tl_10__mag")
def tl_10(k, n):
    curved_mag(k, .0280, .0800, .0960, 0, 3, GUNMETAL, (-.3, 0, .3), .0040, False)


def pistol_mag(k, h, foot_y, foot_z, foot_w):
    k.push((0, 0, 0), (-14, 0, 0))
    if h:
        k.box((.0220, h, .0340), (0, -h / 2 + .004, 0), STEEL.shade(.45), bevel=.0030)
        for i in range(int(h / .0125)):
            for s in (-1, 1):
                k.cyl(.0016, .0004, (s * .0111, -.006 - i * .0125, .0080), HOLE, (0, 0, 90), sides=8, bevel=0, fine=1)
    k.box((foot_w, .0090, .0500), (0, -h if h else 0, .0010), POLY, bevel=.0024)
    k.pop()


@g_("h9_15__mag")
def h9_15(k, n):
    pistol_mag(k, 0, 0, 0, .0290)


@g_("h9_24__mag")
def h9_24(k, n):
    pistol_mag(k, .0500, 0, 0, .0290)


@g_("h9_33__mag")
def h9_33(k, n):
    pistol_mag(k, .0940, 0, 0, .0270)


@g_("h9_long")
def h9_long(k, n):
    out(k, (0, 0, .004), [(.0071, 0), (.0071, .0120), (.0066, .0124), (.0066, .0230), (.0058, .0245), (.0050, .0245), (.0046, .0240), (.0046, .0060)], STAINLESS, 22)
    out(k, (0, 0, .004), [(.0046, .0060), (0, .0060)], HOLE, 10)
    for i in range(7):
        out(k, (0, 0, -.0088 - i * .0014), [(.0066, 0), (.0071, .0004), (.0066, .0008)], BRASS, 18, 1)


# --------------------------------------------------------------------------------------------------------- at the muzzle
def slots_round(k, r, z, many, w, l, a0=0.0, a1=TAU, fine=0):
    for i in range(many):
        a = a0 + (a1 - a0) * i / many
        k.box((w, .0010, l), (math.sin(a) * r, math.cos(a) * r, z), HOLE, (0, 0, -math.degrees(a)), bevel=.0004, fine=fine)


def wrench(k, z, r, mat):
    end(k, ring(r, 6, 30), z - .0060, z, mat, .0008)


@g_("birdcage")
def birdcage(k, n):
    barrel(k, (0, 0, 0), .0420, .0108, .0056, GUNMETAL, .0016, deep=.0280)
    slots_round(k, .0108, -.0250, 5, .0036, .0220, -1.7, 1.7 + 3.4 / 4)
    for s in (-1, 1):
        k.box((.0010, .0100, .0070), (s * .0105, 0, -.0060), GUNMETAL, bevel=.0004)


@g_("comp_rifle")
def comp_rifle(k, n):
    barrel(k, (0, 0, 0), .0500, .0113, .0056, GUNMETAL, .0016)
    for z in (-.018, -.030, -.041):
        k.box((.0110, .0012, .0060), (0, .0111, z), HOLE, bevel=.0004)
        for s in (-1, 1):
            k.box((.0060, .0010, .0060), (s * .0085, .0076, z), HOLE, (0, 0, -s * 48), bevel=.0003, fine=2)
    wrench(k, -.0010, .0122, GUNMETAL)


@g_("comp_9")
def comp_9(k, n):
    side(k, [(0, -.0130), (0, .0130), (-.0280, .0130), (-.0300, .0110), (-.0300, -.0090), (-.0260, -.0130)], .0240, GUNMETAL, bevel=.0020)
    for z in (-.012, -.022):
        k.box((.0120, .0010, .0060), (0, .0131, z), HOLE, bevel=.0004)
    k.cyl(.0062, .0006, (0, 0, -.0301), HOLE, (90, 0, 0), sides=16, bevel=0)
    for s in (-1, 1):
        k.box((.0008, .0130, .0050), (s * .0121, .0010, -.0170), HOLE, (-14, 0, 0), bevel=.0003)
    pin(k, .0122, -.0090, -.0070, .0016, HOLE)


@g_("brake")
def brake(k, n):
    out(k, (0, 0, 0), [(0, 0), (.0118, 0), (.0118, .0180), (.0100, .0200)], GUNMETAL, 22)
    side(k, [(-.0190, -.0100), (-.0190, .0100), (-.0220, .0120), (-.0660, .0120), (-.0690, .0100), (-.0690, -.0100), (-.0660, -.0120), (-.0220, -.0120)], .0320, GUNMETAL, bevel=.0024)
    for z in (-.032, -.046, -.059):
        for s in (-1, 1):
            k.box((.0012, .0150, .0080), (s * .0160, 0, z), HOLE, (0, 0, 0), bevel=.0005)
        k.cyl(.0018, .0006, (0, .0121, z), HOLE, sides=8, bevel=0, fine=1)
    k.cyl(.0056, .0006, (0, 0, -.0691), HOLE, (90, 0, 0), sides=16, bevel=0)
    wrench(k, -.0060, .0124, GUNMETAL)


def can(k, long, r, hole, name):
    out(k, (0, 0, 0), [(.0070, 0), (r - .001, 0), (r, .0010), (r, .0200), (r - .0008, .0208), (r - .0008, long - .0180), (r, long - .0172), (r, long - .0020), (r - .0020, long), (hole + .001, long), (hole, long - .0010), (hole, long - .02)], MATTE, 30)
    out(k, (0, 0, 0), [(hole, long - .02), (0, long - .02)], HOLE, 12)
    for i in range(18):                                 # for the hand that unscrews it
        a = TAU * i / 18
        k.box((.0018, .0010, .0150), (math.sin(a) * r, math.cos(a) * r, -.0110), HOLE, (0, 0, -math.degrees(a)), bevel=0, fine=0 if i % 2 == 0 else 1)
    for i in range(6):
        a = TAU * i / 6
        k.cyl(.0016, .0006, (math.sin(a) * r * .68, math.cos(a) * r * .68, -long), HOLE, (90, 0, 0), sides=8, bevel=0, fine=1)
    word(k, name, r * .42, -r + .0006, 0, -long * .5, WHITE.shade(.55), 2, HEAVY)


@g_("can_9")
def can_9(k, n):
    can(k, .1740, .0170, .0055, "HUSH 9")


@g_("can_rifle")
def can_rifle(k, n):
    can(k, .1890, .0200, .0055, "HUSH 30")


@g_("can_12")
def can_12(k, n):
    end(k, [(-.0130, -.0360), (.0130, -.0360), (.0230, -.0260), (.0230, .0140), (.0130, .0240), (-.0130, .0240), (-.0230, .0140), (-.0230, -.0260)], -.2400, 0, MATTE, .0020)
    for i in range(5):
        z = -.0300 - i * .0450
        for s in (-1, 1):
            k.box((.0008, .0360, .0020), (s * .0230, -.0060, z), HOLE, bevel=0, fine=0 if i % 2 == 0 else 1)
    k.cyl(.0100, .0008, (0, 0, -.2401), HOLE, (90, 0, 0), sides=20, bevel=0)
    for x, y in ((-.014, -.028), (.014, -.028), (-.014, .016), (.014, .016)):
        k.cyl(.0024, .0010, (x, y, -.2403), STEEL, (90, 0, 0), sides=10, bevel=0, fine=1)
    word(k, "FOGBANK 12", .0130, -.0232, -.0060, -.1200, WHITE.shade(.55), 2, HEAVY)


@g_("choke")
def choke(k, n):
    barrel(k, (0, 0, 0), .0400, .0132, .0082, BLUED, .0016)
    for i in range(22):
        a = TAU * i / 22
        k.box((.0014, .0008, .0140), (math.sin(a) * .0132, math.cos(a) * .0132, -.0280), HOLE, (0, 0, -math.degrees(a)), bevel=0, fine=0 if i % 2 == 0 else 1)
    word(k, "FULL", .0050, -.0134, 0, -.0100)


# --------------------------------------------------------------------------------------------------------------- sights
def clamp(k, half, w=.0300, h=.0090, screws=1, mat=MATTE):
    """What holds on to a rail, its top at h."""
    end(k, [(-w * .5, -.0020), (-w * .36, -.0036), (-.0106, -.0010), (.0106, -.0010), (w * .36, -.0036), (w * .5, -.0020), (w * .5, h * .7), (w * .42, h), (-w * .42, h), (-w * .5, h * .7)], -half, half, mat, .0008)
    for i in range(screws):
        z = (i - (screws - 1) / 2) * half * 1.1
        k.push((w * .5, h * .25, z), (0, 0, -90))
        k.cyl(.0050, .0050, (0, .0020, 0), STEEL.shade(.5), sides=6, bevel=.0006)
        k.box((.0070, .0010, .0010), (0, .0050, 0), HOLE, bevel=0, fine=1)
        k.pop()


def hollow(k, at, r, hole, z0, z1, mat=MATTE, sides=26, lip=.0008):
    """An open tube along z: what one looks through."""
    l = z1 - z0
    out(k, (at[0], at[1], z1), [(hole, 0), (r - lip, 0), (r, lip), (r, l - lip), (r - lip, l), (hole, l)], mat, sides)
    out(k, (at[0], at[1], z1), [(hole, l), (hole, 0)], HOLE, sides)


def turret(k, at, turn, r, h, fine=0):
    k.push(at, turn)
    k.lathe([(r * 1.1, 0), (r * 1.1, h * .25), (r, h * .3), (r, h * .92), (r * .88, h), (0, h)], (0, 0, 0), MATTE, sides=20)
    for i in range(18):
        a = TAU * i / 18
        k.box((.0008, h * .5, .0010), (math.sin(a) * r, h * .62, math.cos(a) * r), HOLE, (0, math.degrees(a), 0), bevel=0, fine=1)
    k.box((.0012, .0004, r * 1.5), (0, h + .0001, 0), WHITE.shade(.6), bevel=0, fine=1)
    k.pop()


@g_("three_dot__slide")
def three_dot(k, n):
    # the notch is 4.6 mm wide, its floor 3.5 mm up
    end(k, [(-.0089, 0), (.0089, 0), (.0089, .0078), (.0023, .0078), (.0023, .0035), (-.0023, .0035), (-.0023, .0078), (-.0089, .0078)], -.0050, .0030, MATTE, .0002)
    for s in (-1, 1):
        k.cyl(.0012, .0004, (s * .0056, .0053, .0031), DOT, (90, 0, 0), sides=12, bevel=0)
    side(k, [(-.1470, 0), (-.1470, .0078), (-.1500, .0078), (-.1560, .0020), (-.1560, 0)], .0036, MATTE, bevel=.0002)
    k.cyl(.0012, .0004, (0, .0052, -.1469), DOT, (90, 0, 0), sides=12, bevel=0)


@g_("six_blade")
def six_blade(k, n):
    end(k, [(-.0082, 0), (.0082, 0), (.0082, .0068), (.0022, .0068), (.0022, .0031), (-.0022, .0031), (-.0022, .0068), (-.0082, .0068)], .0050, .0110, MATTE, .0002)
    side(k, [(.0050, 0), (.0050, .0040), (-.0200, .0010), (-.0200, 0)], .0110, MATTE, bevel=.0004)
    pin(k, .0083, .0030, .0080, .0014, slot=True)


@g_("flip_irons")
def flip_irons(k, n):
    clamp(k, .0130, .0280, .0100)
    for s in (-1, 1):
        side(k, [(-.0040, .0080), (-.0040, .0260), (.0040, .0260), (.0040, .0080)], .0050, MATTE, s * .0115, .0008)
    k.box((.0170, .0050, .0050), (0, .0265, 0), MATTE, bevel=.0008)
    k.box((.0050, .0100, .0040), (0, .0255, 0), MATTE, bevel=.0006)
    hollow(k, (0, .0360), .0082, .0031, -.0025, .0025, MATTE, 24, .0005)
    turret(k, (.0140, .0200, 0), (0, 0, -90), .0050, .0050)
    pin(k, -.0143, .0110, 0, .0018)


@g_("flip_irons__front")
def flip_front(k, n):
    clamp(k, .0110, .0280, .0100)
    for s in (-1, 1):                                        # the ears, leaning out
        side(k, [(-.0055, .0080), (-.0050, .0300), (-.0030, .0430), (.0030, .0430), (.0050, .0300), (.0055, .0080)], .0030, MATTE, s * .0125, .0008)
    k.box((.0260, .0040, .0100), (0, .0120, 0), MATTE, bevel=.0010)
    out_ = [(0, .0130), (.0022, .0130), (.0022, .0240), (.0011, .0260), (.0011, .0360), (0, .0360)]
    k.lathe(out_, (0, 0, 0), MATTE, sides=10)
    pin(k, -.0143, .0110, 0, .0018)


@g_("ghost_ring")
def ghost_ring(k, n):
    clamp(k, .0150, .0260, .0080)
    hollow(k, (0, .0150), .0088, .0042, -.0020, .0020, MATTE, 24, .0005)
    for s in (-1, 1):
        side(k, [(-.0060, .0060), (-.0030, .0160), (.0030, .0160), (.0050, .0060)], .0030, MATTE, s * .0105, .0006)
    turret(k, (.0120, .0110, 0), (0, 0, -90), .0036, .0040)


@g_("mini_reflex__slide")
def mini_reflex(k, n):
    k.box((.0255, .0060, .0450), (0, .0030, 0), MATTE, bevel=.0014)
    side(k, [(.0060, .0050), (.0070, .0120), (.0200, .0125), (.0215, .0050)], .0250, MATTE, bevel=.0018)
    x, y0, y1 = .0143, .0040, .0287
    for s in (-1, 1):
        side(k, [(-.0165, y0), (-.0165, y1 - .002), (-.0145, y1), (-.0090, y1), (-.0075, y1 - .002), (-.0060, .0120), (.0040, y0)], .0022, MATTE, s * .0132, .0005)
    k.box((.0286, .0024, .0080), (0, .0275, -.0120), MATTE, bevel=.0008)
    k.box((.0270, .0022, .0080), (0, .0070, -.0120), MATTE, bevel=.0004)
    k.cyl(.0022, .0010, (0, .0082, .0040), glow("ff2010", .8), (60, 0, 0), sides=8, bevel=0, fine=1)
    for s in (-1, 1):
        k.cyl(.0022, .0006, (s * .0090, .0062, .0010), STEEL, sides=10, bevel=.0002, fine=1)
        k.cyl(.0034, .0010, (s * .0128, .0085, .0140), RUB, (0, 0, 90), sides=12, bevel=.0003, fine=1)
    word(k, "PIPIT", .0034, -.0128, .0032, .0100)


@g_("red_dot")
def red_dot(k, n):
    clamp(k, .0150, .0300, .0080)
    side(k, [(-.0150, .0060), (-.0100, .0240), (.0100, .0240), (.0150, .0060)], .0180, MATTE, bevel=.0014)
    hollow(k, (0, .0360), .0160, .0130, -.0215, .0215, MATTE, 32, .0012)
    for z in (-.0200, .0200):
        hollow(k, (0, .0360), .0172, .0130, z - .0025, z + .0025, MATTE, 32, .0008)
    turret(k, (.0150, .0360, 0), (0, 0, -90), .0066, .0098)
    turret(k, (0, .0510, 0), (0, 0, 0), .0052, .0078)
    word(k, "TERN 2", .0044, -.0092, .0150, 0, fine=2, font=HEAVY)


@g_("holo")
def holo(k, n):
    clamp(k, .0430, .0320, .0090, 2)
    side(k, [(-.0420, .0060), (-.0400, .0200), (.0070, .0215), (.0100, .0060)], .0360, MATTE, bevel=.0030)
    side(k, [(.0180, .0060), (.0180, .0180), (.0400, .0170), (.0420, .0060)], .0360, MATTE, bevel=.0030)
    end(k, [(-.0198, .0080), (-.0166, .0080), (-.0166, .0496), (.0166, .0496), (.0166, .0080), (.0198, .0080), (.0198, .0470), (.0140, .0528), (-.0140, .0528), (-.0198, .0470)], -.0110, .0350, MATTE, .0008)
    for i, z in enumerate((.0240, .0340)):                       # its two buttons, up and down
        k.box((.0090, .0024, .0070), ((-.0070, .0070)[i], .0185, .0300), RUB, bevel=.0008, fine=1)
    k.cyl(.0060, .0040, (.0190, .0130, -.0300), MATTE, (0, 0, 90), sides=16, bevel=.0008)
    for s in (-1, 1):
        for z in (-.006, .030):
            pin(k, s * .0200, .0440, z, .0016, HOLE)
    word(k, "LOOKOUT", .0050, -.0181, .0140, -.0170, fine=2, font=HEAVY)


@g_("prism_3")
def prism_3(k, n):
    clamp(k, .0250, .0320, .0090, 2)
    side(k, [(-.0220, .0070), (-.0190, .0270), (.0190, .0270), (.0220, .0070)], .0270, MATTE, bevel=.0020)
    side(k, [(-.0200, .0240), (-.0200, .0500), (-.0140, .0530), (.0140, .0530), (.0200, .0500), (.0200, .0240)], .0360, MATTE, bevel=.0040)
    hollow(k, (0, .0360), .0180, .0130, .0190, .0380, MATTE, 30, .0014)
    hollow(k, (0, .0360), .0170, .0140, -.0400, -.0190, MATTE, 30, .0014)
    k.cyl(.0140, .0010, (0, .0360, -.0340), LENS, (90, 0, 0), sides=26, bevel=0)
    turret(k, (0, .0525, 0), (0, 0, 0), .0068, .0105)
    turret(k, (.0175, .0400, 0), (0, 0, -90), .0068, .0080)
    word(k, "3x", .0070, -.0182, .0390, 0, fine=2, font=HEAVY)


def scope(y, back, r_eye, hole, r_tube, z_front, r_bell, bell, half, name):
    def f(k, n):
        # eyepiece, open behind its rubber; the tube; the bell in front
        hollow(k, (0, y), r_eye, hole, back - .050, back - .006, MATTE, 32, .0020)
        hollow(k, (0, y), r_eye + .0014, hole + .001, back - .0070, back + .0010, RUB, 32, .0010)
        for i in range(16):
            a = TAU * i / 16
            k.box((.0016, .0010, .0100), (math.sin(a) * r_eye, y + math.cos(a) * r_eye, back - .0360), HOLE, (0, 0, -math.degrees(a)), bevel=0, fine=0 if i % 2 == 0 else 1)
        l = back - .050 - (z_front + bell)
        out(k, (0, y, back - .050), [(0, 0), (r_eye - .001, 0), (r_tube, .0060), (r_tube, l - .012), (r_bell - .001, l)], MATTE, 28)
        hollow(k, (0, y), r_bell, r_bell - .0030, z_front, z_front + bell, MATTE, 32, .0014)
        k.cyl(r_bell - .0030, .0010, (0, y, z_front + .0060), LENS, (90, 0, 0), sides=28, bevel=0)
        for z in (.028, -.030):                                 # rings
            k.push((0, 0, z))
            clamp(k, .0070, .0300, .0100)
            side(k, [(-.0070, .0080), (-.0070, y), (.0070, y), (.0070, .0080)], .0200, MATTE, bevel=.0014)
            out(k, (0, y, .0070), [(r_tube, 0), (r_tube + .0034, 0), (r_tube + .0034, .0140), (r_tube, .0140)], MATTE, 28)
            for s in (-1, 1):
                k.box((.0060, .0070, .0110), (s * (r_tube + .0030), y, 0), MATTE, bevel=.0010)
                for q in (-.0030, .0030):
                    k.cyl(.0014, .0006, (s * (r_tube + .0030), y + .0036, q), STEEL, sides=8, bevel=0, fine=1)
            k.pop()
        k.box((r_tube * 2.1, r_tube * 1.9, .0260), (0, y, 0), MATTE, bevel=.0050)
        turret(k, (0, y + r_tube * .9, 0), (0, 0, 0), .0082, .0130)
        turret(k, (r_tube * .9, y, 0), (0, 0, -90), .0082, .0120)
        if bell > .06:
            turret(k, (-r_tube * .9, y, 0), (0, 0, 90), .0090, .0090)
        k.push((0, y, back - .058))                            # the ring that magnifies, with its fin
        out(k, (0, 0, .006), [(r_tube, 0), (r_tube + .0026, .0004), (r_tube + .0026, .0116), (r_tube, .0120)], MATTE, 28)
        k.box((.0040, .0060, .0090), (0, r_tube + .0040, 0), MATTE, bevel=.0010)
        k.pop()
        word(k, name, .0056, -r_eye - .0003, y, back - .0200, WHITE.shade(.8), 1, HEAVY)
    return f


g_("scope_1_6")(scope(.038, .130, .0210, .0182, .0150, -.130, .0170, .050, .038, "OSPREY 1-6"))
g_("scope_4")(scope(.036, .115, .0190, .0167, .0130, -.165, .0210, .060, .038, "OSPREY 4"))
g_("scope_3_12")(scope(.044, .135, .0220, .0187, .0150, -.200, .0280, .075, .038, "OSPREY 3-12"))


# ------------------------------------------------------------------------------------------------- under and at the side
def under_clamp(k, half, w=.0260):
    end(k, [(-w / 2, -.0100), (w / 2, -.0100), (w / 2, .0010), (w * .42, .0030), (.0106, .0004), (-.0106, .0004), (-w * .42, .0030), (-w / 2, .0010)], -half, half, SMOOTH, .0010)
    for s in (-1, 1):
        pin(k, s * w / 2, -.0040, 0, .0030, slot=True)


@g_("grip_vertical")
def grip_vertical(k, n):
    under_clamp(k, .0170, .0270)
    k.push((0, -.0080, 0), (4, 0, 0))
    k.lathe([(0, -.0750), (.0130, -.0750), (.0150, -.0720), (.0148, -.0600), (.0132, -.0400), (.0140, -.0150), (.0160, 0)], (0, 0, 0), POLY, sides=24, squash=(.92, 1))
    for i in range(8):
        k.lathe([(.0146, -.0630 + i * .0065), (.0156, -.0620 + i * .0065), (.0156, -.0600 + i * .0065), (.0146, -.0590 + i * .0065)], (0, 0, 0), RUB, sides=22, squash=(.92, 1), fine=0 if i % 2 == 0 else 1)
    k.lathe([(0, -.0790), (.0120, -.0790), (.0146, -.0770), (.0146, -.0745)], (0, 0, 0), SMOOTH, sides=20, squash=(.92, 1))
    k.pop()


@g_("grip_angled")
def grip_angled(k, n):
    under_clamp(k, .0350)
    side(k, [(-.0350, -.0060), (-.0350, -.0120), (-.0240, -.0190), (-.0060, -.0220), (.0160, -.0330), (.0300, -.0430), (.0370, -.0400), (.0360, -.0240), (.0350, -.0060)], .0250, POLY, bevel=.0055)
    for i in range(7):
        for s in (-1, 1):
            k.box((.0008, .0170 + i * .0010, .0016), (s * .0125, -.0170 - i * .0014, -.0080 + i * .0060), HOLE, (-38, 0, 0), bevel=0, fine=0 if i % 2 == 0 else 1)


@g_("bipod")
def bipod(k, n):
    """Folded forward."""
    end(k, [(-.0170, -.0130), (.0170, -.0130), (.0170, .0010), (.0140, .0030), (.0106, .0004), (-.0106, .0004), (-.0140, .0030), (-.0170, .0010)], -.0150, .0150, MATTE, .0014)
    k.cyl(.0070, .0440, (0, -.0190, .0060), MATTE, (0, 0, 90), sides=16, bevel=.0010)
    for s in (-1, 1):
        out(k, (s * .0140, -.0200, .0140), [(0, 0), (.0062, 0), (.0062, .1050), (.0050, .1060), (.0050, .1640)], MATTE, 14)
        out(k, (s * .0140, -.0200, -.0900), [(.0070, 0), (.0070, .0120)], MATTE, 14)
        for i in range(5):
            k.cyl(.0012, .0004, (s * .0190, -.0200, -.1060 - i * .0080), HOLE, (0, 0, 90), sides=6, bevel=0, fine=1)
        out(k, (s * .0140, -.0200, -.1480), [(.0052, 0), (.0076, .0020), (.0076, .0180), (.0050, .0220), (0, .0220)], RUB, 14)
        for i in range(11):                                     # springs
            out(k, (s * .0140, -.0110, -.0040 - i * .0030), [(.0020, 0), (.0026, .0008), (.0020, .0016)], STEEL, 8, 1)


@g_("light")
def light(k, n):
    """On the right of a rail, its clamp toward the gun (-x)."""
    side(k, [(-.0080, -.0100), (-.0080, .0100), (.0180, .0100), (.0180, -.0100)], .0140, MATTE, -.0060, .0016)
    out(k, (0, 0, .0325), [(0, 0), (.0100, 0), (.0110, .0010), (.0110, .0480), (.0135, .0540), (.0135, .0730), (.0115, .0735), (.0115, .0710)], MATTE, 26)
    k.cyl(.0113, .0006, (0, 0, -.0390), glow("f4f8ff", .25), (90, 0, 0), sides=24, bevel=0)
    k.lathe([(.0040, 0), (.0100, .006)], (0, 0, -.0388), CHROME, (-90, 0, 0), 18, fine=1)
    for i in range(4):
        out(k, (0, 0, -.0240 - i * .0036), [(.0135, 0), (.0140, .0006), (.0140, .0018), (.0135, .0024)], MATTE, 24, 1)
    out(k, (0, 0, .0360), [(0, 0), (.0070, 0), (.0070, .0040)], RUB, 16)
    pin(k, .0112, 0, .0080, .0030, slot=True)
    word(k, "BEACON", .0044, .0113, .0010, -.0050, fine=1, font=HEAVY)


@g_("laser")
def laser(k, n):
    side(k, [(-.0250, -.0100), (-.0250, .0120), (.0220, .0120), (.0250, .0080), (.0250, -.0120), (-.0230, -.0120)], .0220, MATTE, bevel=.0020)
    out(k, (0, .0020, -.0240), [(.0056, 0), (.0056, .0016), (.0036, .0018)], STEEL, 16)
    k.cyl(.0035, .0008, (0, .0020, -.0254), glow("ff2010", 1.2), (90, 0, 0), sides=14, bevel=0)
    k.box((.0100, .0020, .0140), (0, .0125, .0110), RUB, bevel=.0008)
    k.box((.0008, .0100, .0200), (.0111, -.0010, 0), PAINT.of("e8c01c"), bevel=0, fine=1)
    word(k, "LASER", .0040, .0117, .0010, 0, HOLE, 1, HEAVY)


@g_("light_laser")
def light_laser(k, n):
    side(k, [(-.0240, -.0130), (-.0240, .0110), (-.0200, .0130), (.0250, .0130), (.0280, .0100), (.0280, -.0130)], .0280, MATTE, bevel=.0026)
    out(k, (0, .0010, -.0220), [(.0120, 0), (.0120, .0170), (.0110, .0180), (.0098, .0180), (.0098, .0160)], MATTE, 24)
    k.cyl(.0097, .0006, (0, .0010, -.0385), glow("f4f8ff", .25), (90, 0, 0), sides=22, bevel=0)
    out(k, (0, -.0145, -.0200), [(0, 0), (.0046, 0), (.0046, .0060), (.0030, .0062)], MATTE, 14)
    k.cyl(.0030, .0006, (0, -.0145, -.0262), glow("ff2010", 1.2), (90, 0, 0), sides=12, bevel=0)
    for s in (-1, 1):
        k.box((.0060, .0090, .0060), (s * .0090, -.0020, .0300), RUB, bevel=.0012)
        for i in range(5):
            k.box((.0008, .0140, .0014), (s * .0141, .0010, -.0140 + i * .0040), HOLE, bevel=0, fine=1)
    pin(k, .0142, -.0080, .0120, .0024, slot=True)
