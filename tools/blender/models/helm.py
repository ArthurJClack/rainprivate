"""What the boats one steers are fitted out with (src/view/boat_mesh.gd puts it in, data/boats.json says where): engines, seats,
levers, lines. The game's own directions: the bow is -z, what faces aft is +z. The hull itself is drawn by the game."""
import math

from kit import CAST, CHROME, FABRIC, PAINT, PAPER, PLASTIC, RAW, RUBBER, STEEL, WOOD, ZINC, Mat, glow
from . import model
from .shops import BLACK, RED, WHITE
from .tools import BRASS, HEAVY, SANS, TAU, rod

VINYL = Mat("vinyl", "d8ccb0")
SEAM = Mat("vinyl", "8c8068")


def oval(k, y, z, w, d, n=20, square=2.6):
    """A ring round (0, y, z), w and d half as wide and deep, between a circle and a box."""
    n = (n, 12, 8)[k.lod]
    out = []
    for i in range(n):
        a = TAU * i / n
        c, s = math.cos(a), math.sin(a)
        out.append((math.copysign(abs(c) ** (2 / square), c) * w, y, z + math.copysign(abs(s) ** (2 / square), s) * d))
    return out[::-1]


@model("helm", "motor", 3)
def motor(k, n):
    """An outboard, built round the pin it turns on at the top of the transom: 40, 150 and 300 horses, all as large here."""
    c = (PAINT.of("16181b"), PAINT.of("e2e4e4"), PAINT.of("0c0d10"))[n]
    trim = (PAINT.of("b8241a"), PAINT.of("1f4a86"), STEEL.of("9aa0a4"))[n]
    leg = (PAINT.of("24272b"), PAINT.of("c6cacb"), PAINT.of("17191d"))[n]
    # the bracket that clamps on, its ram, the pin
    for s in (-1, 1):
        k.box((.035, .34, .10), (s * .085, -.09, -.035), leg.shade(.8), bevel=.008)
        k.cyl(.024, .05, (s * .085, .055, .01), ZINC, (0, 0, 90), sides=14, fine=1)
        for y in (-.02, -.20):
            k.bolt((s * .104, y, -.05), .010, ZINC, (0, 0, -90 * s))
        if n == 0:                                    # screw clamps on the small one
            k.cyl(.009, .09, (s * .085, -.10, -.10), ZINC, (90, 0, 0), sides=8, fine=1)
            k.box((.012, .075, .010), (s * .085, -.10, -.148), ZINC, (0, 0, 35 * s), bevel=.003, fine=1)
    k.cyl(.022, .21, (0, .05, .0), CHROME, (0, 0, 90), sides=12)
    k.cyl(.020, .20, (0, -.10, .025), CHROME, (14, 0, 0), sides=12, fine=1)
    k.cyl(.033, .15, (0, -.17, .012), leg.shade(.7), (14, 0, 0), sides=14, fine=1)
    k.box((.13, .30, .09), (0, -.05, .075), leg, bevel=.022)
    # the lower pan, the cowl
    pan = [oval(k, y, .175 + dz, w, d) for y, w, d, dz in ((.075, .085, .15, .01), (.10, .125, .22, 0), (.135, .160, .285, 0), (.165, .168, .298, 0))]
    k.loft(pan, leg, angle=40)
    k.loft([oval(k, y, .175, .162, .291) for y in (.163, .176)], RUBBER, angle=30)
    shape = (((.176, .168, .298, 0), (.24, .174, .305, 0), (.34, .172, .300, .002), (.44, .162, .280, .004), (.51, .140, .240, .004), (.545, .105, .185, 0), (.556, .05, .10, 0)),
             ((.176, .168, .298, 0), (.26, .176, .310, 0), (.38, .170, .305, .010), (.48, .152, .275, .020), (.545, .122, .215, .024), (.572, .080, .140, .022), (.580, .03, .06, .02)),
             ((.176, .168, .300, 0), (.24, .180, .315, 0), (.36, .176, .310, .006), (.47, .158, .285, .022), (.55, .128, .228, .038), (.590, .084, .150, .044), (.602, .03, .06, .044)))[n]
    k.loft([oval(k, y, .175 + dz, w, d, square=2.9) for y, w, d, dz in shape], c, angle=50)
    def wide(y):                                      # the cowl's own size at a height
        for a, b in zip(shape, shape[1:]):
            if y <= b[0]:
                t = (y - a[0]) / (b[0] - a[0])
                return [a[i] + (b[i] - a[i]) * t for i in (1, 2, 3)]
        return shape[-1][1:]
    for y0, y1 in ((.262, .306), (.314, .319)):       # a band all the way round
        ys = [y0] + [a[0] for a in shape if y0 < a[0] < y1] + [y1]
        k.loft([oval(k, y, .175 + q[2], q[0] + .0016, q[1] + .0016, square=2.9) for y, q in ((y, wide(y)) for y in ys)], trim, angle=50, caps=False)
    for s in (-1, 1):
        # the maker's name, vents, a latch
        k.text("TIDEWELL", .050, (s * (wide(.39)[0] + .0025), .372, .175), WHITE if n != 1 else trim, (0, s * 90, 0), font=HEAVY, depth=0, fine=2, res=2)
        k.text(("40", "150", "300")[n], .036, (s * (wide(.29)[0] + .004), .270, .115 if s > 0 else .235), WHITE, (0, s * 90, 0), font=SANS, depth=0, fine=1, res=1)
        k.text(("2 STROKE", "FOUR STROKE", "V8 OFFSHORE")[n], .015, (s * (wide(.29)[0] + .004), .278, .215 if s > 0 else .135), WHITE, (0, s * 90, 0), font=SANS, depth=0, fine=1, res=1)
        for i in range(5):
            k.box((.012, .012, .085), (s * (.150 - .004 * i), .455 + i * .017 - (.02 if n == 0 else 0), .355 - .010 * i), BLACK, (0, 0, s * 26), bevel=.002, fine=1)
        k.box((.012, .045, .030), (s * .172, .170, .33), ZINC, bevel=.003, fine=1)
    k.box((.19, .035, .02), (0, .20, .486), leg.shade(.6), bevel=.008, fine=1)          # a grip to tilt it by
    # midsection, exhaust, the plate over the screw
    mid = [oval(k, y, z, w, d, 14, 2.0) for y, z, w, d in ((.09, .165, .075, .140), (-.02, .165, .058, .120), (-.22, .175, .046, .108), (-.42, .19, .042, .112), (-.50, .205, .050, .135))]
    k.loft(mid[::-1], leg, angle=50)
    k.cut([(-.06, .02), (.13, .034), (.20, .10), (.205, .30), (.18, .375), (.10, .40), (.04, .375), (-.05, .12)], .014, (0, -.502, .02), leg, (90, 0, 0), bevel=.003)
    k.cut([(.06, .02), (-.13, .034), (-.20, .10), (-.205, .30), (-.18, .375), (-.10, .40), (-.04, .375), (.05, .12)], .014, (0, -.504, .02), leg, (90, 0, 0), bevel=.003)
    k.cut([(-.04, .10), (.04, .10), (.032, .30), (0, .34), (-.032, .30)], .03, (0, -.488, .02), leg.shade(.92), (90, 0, 0), bevel=.004, fine=1)
    k.box((.03, .055, .05), (0, -.535, .335), Mat("steel", "aeb2ae"), (0, 0, 0), bevel=.012, fine=1)          # the zinc the sea may eat
    k.loft([oval(k, y, z, w, d, 12, 1.9) for y, z, w, d in ((-.50, .205, .046, .125), (-.60, .19, .030, .105), (-.69, .185, .030, .105))][::-1], leg, angle=50)
    k.lathe([(0, -.215), (.018, -.205), (.036, -.17), (.050, -.10), (.056, 0), (.055, .09), (.046, .135), (0, .135)], (0, -.74, .185), leg, (90, 0, 0), sides=20)
    for s in (-1, 1):                                 # where it drinks
        for i in range(4):
            k.box((.004, .008, .045), (s * .031, -.625 + i * .016, .125), BLACK, bevel=0, fine=1)
    k.cut([(-.09, 0), (.10, 0), (.085, -.10), (.06, -.185), (.015, -.205), (-.02, -.15)], .012, (0, -.785, .185), leg, (0, -90, 0), bevel=.003)
    # hoses and cables, forward over the transom
    for i, (x, m) in enumerate(((-.05, RUBBER), (-.02, RUBBER), (.02, PLASTIC.of("8a1c14")), (.05, RUBBER))):
        k.tube([(x, .125, -.09), (x * 1.3, .15, -.17), (x * 1.8, .10, -.25), (x * 2.0, -.05, -.29)], .011, m, 7, fine=1)
    if n == 0:                                        # its number, and a scrape
        k.box((.05, .03, .001), (0, -.02, .121), PAPER.of("c8c4b0"), bevel=0, fine=1)
    k.cyl(.004, .05, (.075, .120, .40), Mat("chrome", "9ab0b8"), (0, 0, 70), sides=6, fine=1)      # where the cooling water spits out


@model("helm", "screw", 2)
def screw(k, n):
    """What the outboard turns, about z: three blades of aluminum, or four of steel."""
    m = (CAST.of("2c2f33"), CHROME.of("c4c8ca"))[n]
    k.lathe([(0, -.035), (.040, -.030), (.043, .03), (.036, .09), (.030, .105), (.026, .10), (0, .095)], (0, 0, 0), m, (90, 0, 0), sides=18)
    k.cyl(.013, .03, (0, 0, .11), BRASS, (90, 0, 0), sides=6, fine=1)
    b = 3 + n
    for i in range(b):
        k.push((0, 0, .03), (0, 0, 360 * i / b))
        v, f = [], []
        g = (7, 4, 3)[k.lod]
        for j in range(g + 1):                        # twisted, wide in the middle
            t = j / g
            r = .038 + t * .112
            w = (.036 + .062 * math.sin(min(t * 1.12, 1) * math.pi * .72)) * (1 - max(t - .82, 0) * 4.0)
            a = math.radians(58 - 34 * t)
            for s in (-1, 1):
                v.append((s * w * math.cos(a) + .02 * t * t, r, s * w * math.sin(a) + .016 * t * t))
        for j in range(g):
            q = (2 * j, 2 * j + 1, 2 * j + 3, 2 * j + 2)
            f += [q, q[::-1]]
        k.add(v, f, m, angle=80)
        k.pop()


def stitched(k, size, at, mat, seam, turn=(0, 0, 0), puff=.16, ribs=0, n=7):
    """A cushion with piping round it, and channels sewn across."""
    w, h, d = size
    k.push(at, turn)
    k.soft(size, (0, 0, 0), mat, puff=puff, round_=.42, n=n)
    flat = h < d
    a, b = (w, d) if flat else (w, h)
    o = [(x, y) for x, y in k.rounded(a * .97, b * .97, .05)]
    e = (h if flat else d) * .30
    k.tube([(x, e, y) if flat else (x, y, e) for x, y in o], .0055, seam, 5, close=True, fine=1)
    for i in range(ribs):
        u = (i + 1) / (ribs + 1) - .5
        q = [(-.42 * w, 0), (-.2 * w, 0), (.2 * w, 0), (.42 * w, 0)]
        lift = (h if flat else d) * (.5 + puff * .16)
        k.tube([(x, lift - .007 * (abs(x) > .3 * w), u * b) if flat else (x, u * b, lift - .007 * (abs(x) > .3 * w)) for x, _ in q], .0032, seam, 4, fine=1)
    k.pop()


@model("helm", "seat", 3)
def seat(k, n):
    """The top of the cushion at 0, its back at +z. 0 a runabout's, 1 what one leans on in a go-fast, 2 a patrol boat's, on a spring."""
    if n == 0:
        k.cyl(.17, .012, (0, -.395, 0), Mat("steel", "b8bcbe"), sides=24, bevel=.004)
        for i in range(6):
            k.bolt((math.cos(i * 1.047) * .145, -.389, math.sin(i * 1.047) * .145), .007, CHROME)
        k.lathe([(.075, 0), (.050, .05), (.042, .12), (.042, .24)], (0, -.39, 0), CHROME, sides=20)
        k.box((.30, .025, .30), (0, -.135, 0), BLACK, bevel=.006)
        k.tube([(.10, -.14, -.10), (.24, -.145, -.12), (.27, -.13, -.12)], .007, CHROME, 6, fine=1)
        k.box((.44, .035, .42), (0, -.108, 0), PLASTIC.of("d0ccc0"), bevel=.012)
        stitched(k, (.49, .105, .48), (0, -.045, -.01), VINYL, SEAM, (3, 0, 0), ribs=3)
        stitched(k, (.48, .42, .105), (0, .215, .245), VINYL, SEAM, (188, 0, 0), ribs=3)
        k.soft((.42, .36, .03), (0, .205, .300), PLASTIC.of("d0ccc0"), (9, 0, 0), puff=.1, round_=.5, n=4)
        for s in (-1, 1):
            stitched(k, (.075, .22, .30), (s * .245, .10, .11), Mat("vinyl", "2c4a66"), SEAM, (0, 0, s * 6), n=5)
            k.tube([(s * .15, .455, .32), (s * .14, .49, .325), (0, .505, .325)], .008, CHROME, 7, fine=1)
        k.box((.09, .030, .003), (0, .335, .189), Mat("vinyl", "2c4a66"), (8, 0, 0), bevel=.001, fine=1)
        k.text("KITTIWAKE", .013, (0, .331, .1865), VINYL, (8, 180, 0), font=SANS, depth=0, fine=1, res=1)
    elif n == 1:
        dark, seam = Mat("vinyl", "17181a"), Mat("vinyl", "8a1512")
        k.box((.44, .43, .34), (0, -.345, .03), PLASTIC.of("26282b"), bevel=.02)
        k.box((.40, .26, .008), (0, -.33, .204), PLASTIC.of("1c1e20"), bevel=.004)                       # a locker behind the knees
        k.box((.05, .016, .012), (0, -.225, .212), CHROME, bevel=.004, fine=1)
        k.box((.40, .10, .01), (0, -.50, -.144), RUBBER, bevel=.003, fine=1)
        stitched(k, (.55, .13, .44), (0, -.060, -.02), dark, seam, (4, 0, 0), ribs=4)
        stitched(k, (.55, .47, .13), (0, .235, .235), dark, seam, (189, 0, 0), ribs=5)
        for s in (-1, 1):                             # wings that hold one in place
            k.push((s * .272, .165, .125), (9, s * 7, 0))
            stitched(k, (.095, .36, .29), (0, 0, 0), dark.shade(.8), seam, n=6)
            k.pop()
        k.soft((.50, .44, .035), (0, .225, .305), PLASTIC.of("0e0f11"), (9, 0, 0), puff=.1, round_=.5, n=4)
        k.tube([(-.19, .33, .325), (-.17, .36, .365), (.17, .36, .365), (.19, .33, .325)], .013, STEEL.of("c4c8ca"), 8)
        k.text("NOCTURNE", .030, (0, .375, .160), Mat("vinyl", "b8bcc0"), (9, 180, 0), font=HEAVY, depth=0, fine=1, res=1)
    else:
        blue, seam = Mat("vinyl", "1c2835"), Mat("vinyl", "0c1118")
        k.box((.34, .014, .40), (0, -.545, .02), STEEL.of("8c9294"), bevel=.004)
        for x in (-.13, .13):
            for z in (-.14, .18):
                k.bolt((x, -.538, z), .009, ZINC)
        for s in (-1, 1):                             # it gives when the boat comes down hard
            k.tube([(s * .10, -.535, .17), (s * .10, -.36, -.10), (s * .10, -.19, .10)], .017, STEEL.of("3a3f44"), 8)
            k.cyl(.016, .07, (s * .10, -.36, -.10), ZINC, (0, 0, 90), sides=10, fine=1)
        k.cyl(.019, .28, (0, -.36, .10), CHROME, (18, 0, 0), sides=12)
        if k.lod < 2:
            k.tube([(math.cos(i * .785) * .040, -.47 + i * .0058, .137 - i * .0019 + math.sin(i * .785) * .040) for i in range(40 if k.lod == 0 else 20)], .006, PAINT.of("c8a01c"), 5)
        k.box((.40, .03, .38), (0, -.165, .02), STEEL.of("3a3f44"), bevel=.006)
        stitched(k, (.52, .11, .46), (0, -.052, -.01), blue, seam, (4, 0, 0), ribs=2)
        stitched(k, (.50, .50, .10), (0, .27, .245), blue, seam, (187, 0, 0), ribs=3)
        stitched(k, (.28, .15, .085), (0, .605, .290), blue, seam, (187, 0, 0), n=5)
        for s in (-1, 1):
            k.cyl(.009, .12, (s * .07, .52, .285), CHROME, sides=8, fine=1)
            stitched(k, (.065, .055, .30), (s * .275, .165, .08), blue.shade(.8), seam, n=4)
            k.box((.025, .19, .05), (s * .275, .06, .20), STEEL.of("3a3f44"), bevel=.006)
            k.tube([(s * .19, .40, .205), (s * .17, .10, .165), (s * .10, .03, .02)], .022, FABRIC.of("2a2c2e"), 4, flat=.15, fine=1)
        k.box((.055, .035, .015), (0, .045, .02), PLASTIC.of("a81c14"), (-70, 0, 0), bevel=.003, fine=1)
        k.soft((.46, .46, .03), (0, .265, .300), PLASTIC.of("0e1216"), (7, 0, 0), puff=.1, round_=.5, n=4)
        k.text("PATROL", .032, (0, .43, .3225), Mat("vinyl", "c8ccd0"), (7, 0, 0), font=HEAVY, depth=0, fine=1, res=1)


@model("helm", "bench", 1)
def bench(k, n):
    """Across the stern of a runabout, 1.70 wide, three backs to it."""
    k.box((1.62, .30, .40), (0, -.24, .01), PLASTIC.of("d4d0c6"), bevel=.015)
    for x in (-.40, .40):
        k.box((.62, .20, .006), (x, -.245, -.193), PLASTIC.of("c0bcb2"), bevel=.004)
        k.box((.06, .018, .012), (x, -.165, -.200), CHROME, bevel=.004, fine=1)
        for i in range(5):
            k.box((.20, .006, .004), (x, -.30 + i * .016, -.198), BLACK, bevel=0, fine=1)
    for i in range(3):
        x = (i - 1) * .565
        stitched(k, (.56, .11, .48), (x, -.050, -.01), VINYL, SEAM, (3, 0, 0), ribs=3, n=6)
        stitched(k, (.56, .38, .11), (x, .195, .250), VINYL, SEAM, (188, 0, 0), ribs=2, n=6)
        k.box((.44, .05, .004), (x, .335, .182), Mat("vinyl", "2c4a66"), (8, 0, 0), bevel=0, fine=2)
    k.box((1.64, .34, .02), (0, .175, .305), PLASTIC.of("d4d0c6"), (9, 0, 0), bevel=.006)


@model("helm", "thwart", 1)
def thwart(k, n):
    """A square of foam on the seat of a workboat, held by straps, chewed at one corner."""
    v = Mat("vinyl", "26352c")
    stitched(k, (.45, .045, .30), (0, .020, 0), v, v.shade(.5), puff=.2, ribs=0, n=6)
    for s in (-1, 1):
        k.tube([(s * .13, -.055, -.165), (s * .13, .035, -.150), (s * .13, .049, 0), (s * .13, .035, .150), (s * .13, -.055, .165)], .013, FABRIC.of("1a1b1c"), 4, flat=.15)
        k.box((.036, .006, .028), (s * .13, .049, .06), PLASTIC, bevel=.002, fine=1)
    k.soft((.05, .02, .04), (.20, .030, .125), Mat("foam", "c8a860"), puff=.4, n=3, fine=1)
    k.box((.09, .003, .022), (-.05, .0455, .02), Mat("steel", "9aa0a0"), (0, 14, 0), bevel=0, fine=1)      # tape


@model("helm", "throttle", 3)
def throttle(k, n):
    """One lever for each engine, the box they stand on, a key and a red cord that stops it all."""
    w = .07 + .05 * n
    k.box((w + .035, .012, .17), (0, -.034, .0), BLACK, bevel=.004)
    k.loft([[(x * q, y, z * q + dz) for x, z in ((-w / 2, -.07), (-w / 2, .07), (w / 2, .07), (w / 2, -.07))] for y, q, dz in ((-.03, 1, 0), (.015, .96, 0), (.040, .72, -.002))], (PLASTIC.of("1c1e20"), PLASTIC.of("202326"), STEEL.of("8c9296"))[n if n != 1 else 1], angle=30)
    for i in range(n + 1):
        x = (i - n / 2) * .045
        k.lathe([(0, -.016), (.030, -.016), (.034, 0), (.030, .016), (0, .016)], (x, .034, 0), BLACK, (0, 0, 90), sides=18, fine=2)
        k.tube([(x, .045, 0), (x, .11, -.025), (x, .165, -.047)], [.0095, .008, .0075], CHROME, 9)
        k.soft((.036, .050, .048), (x, .186, -.056), RED if n == 2 else BLACK, (20, 0, 0), puff=.4, round_=.5, n=4)
        k.box((.002, .012, .012), (x + .0185, .186, -.056), WHITE, bevel=0, fine=1)
    for i, t in enumerate(("F", "N", "R")):
        k.text(t, .009, (w / 2 + .010, -.0275, (i - 1) * -.045 - .0 if i != 2 else .050), WHITE, (-90, 0, 0), font=SANS, depth=0, fine=1, res=1)
    k.cyl(.013, .012, (-w / 2 - .002, -.022, .062), CHROME, sides=12, fine=1)
    k.box((.014, .030, .003), (-w / 2 - .002, .0, .062), BRASS, bevel=.001, fine=1)
    if k.lod == 0:                                    # the cord, coiled like a telephone's
        k.tube([(-w / 2 + .02 + math.cos(i * 1.05) * .009 + i * .0012, -.020 - i * .0021 + math.sin(i * 1.05) * .009, .092 + .0004 * i) for i in range(46)], .0028, PLASTIC.of("c01c14"), 4)


@model("helm", "plotter", 2)
def plotter(k, n):
    """A chart on a screen, its face toward +z, .36 x .22, on a bracket: 1 with a depth finder's picture."""
    k.box((.37, .235, .040), (0, 0, -.022), PLASTIC.of("15171a"), bevel=.014)
    k.box((.29, .185, .002), (-.025, .004, -.001), Mat("plastic", "0a1a2a", glow=.35), bevel=0)
    sea = glow("164a7a", .9)
    k.box((.282, .177, .002), (-.025, .004, .0005), sea if n == 0 else glow("07101e", .5), bevel=0)
    if n == 0:
        land = [(-.141, .088), (-.141, -.06), (-.11, -.02), (-.09, -.03), (-.07, .01), (-.085, .04), (-.05, .06), (-.045, .088)]
        k.cut(land, .0010, (-.025, .004, .0020), glow("b89a4a", 1.0), bevel=0, fine=2)
        k.cut([(.03, -.05), (.06, -.062), (.085, -.04), (.07, -.015), (.045, -.02)], .0010, (-.025, .004, .0020), glow("b89a4a", 1.0), bevel=0, fine=2)
        k.tube([(-.05, -.07, .003), (-.04, -.02, .003), (0, .01, .003), (.03, .05, .003), (.08, .075, .003)], .0014, glow("e83ac0", 1.6), 4, fine=1)
        k.cut([(0, .010), (.006, -.008), (0, -.004), (-.006, -.008)], .001, (-.020, .012, .0035), glow("ffffff", 1.8), (0, 0, -40), bevel=0, fine=1)
        for x, y, t in ((.02, .06, "42"), (.09, .02, "118"), (-.02, -.05, "17"), (.10, -.07, "63")):
            k.text(t, .008, (x - .025, y, .003), glow("a8d0f0", 1.2), font=SANS, depth=0, fine=1, res=1)
    else:
        g = (22, 10, 6)[k.lod]
        pts = [(-.141 + .282 * i / g, -.045 + .022 * math.sin(i * .55) + .012 * math.sin(i * 1.7)) for i in range(g + 1)]
        k.cut([(-.141, -.0885)] + pts[::1] + [(.141, -.0885)], .0010, (-.025, .004, .0020), glow("e07818", 1.3), bevel=0)
        for i in range(9):
            x = k.r.uniform(-.12, .12)
            k.tube([(x - .037, .0, .003), (x - .030 + .005, .008 + k.r.uniform(-.0, .004), .003), (x - .018, 0, .003)], .0018, glow(("e8e020", "30d060")[i % 2], 1.4), 4, fine=1, at=(0, k.r.uniform(-.03, .07), 0))
        k.text("86 FT", .022, (-.115, .065, .003), glow("ffffff", 1.6), font=HEAVY, depth=0, fine=1, res=1)
    for i in range(6):
        k.box((.026, .013, .005), (.150, .075 - i * .028, .000), PLASTIC.of("30343a"), bevel=.003, fine=1)
    k.lathe([(.013, 0), (.013, .012), (.010, .014), (0, .014)], (.150, -.092, -.002), PLASTIC.of("3a3e44"), (90, 0, 0), sides=14, fine=1)
    k.text("SOUNDLINE", .008, (-.10, -.1015, .0), PAINT.of("c8ccd0"), font=SANS, depth=0, fine=1, res=1)
    for s in (-1, 1):
        k.box((.012, .13, .045), (s * .192, -.075, -.03), BLACK, bevel=.004)
        k.lathe([(0, 0), (.019, 0), (.019, .012), (0, .012)], (s * .198, -.01, -.025), BLACK, (0, 0, -90 * s), sides=10, fine=1)
    k.box((.40, .010, .07), (0, -.140, -.03), BLACK, bevel=.003)


@model("helm", "vhf", 1)
def vhf(k, n):
    """The radio, its face toward +z, the microphone on a cord beside it."""
    k.box((.20, .075, .11), (0, 0, -.055), PLASTIC.of("16181b"), bevel=.006)
    k.box((.075, .032, .002), (-.035, .010, .001), glow("e8a030", 1.2), bevel=0)
    k.text("16", .020, (-.035, .010, .0025), Mat("plastic", "181008"), font=HEAVY, depth=0, fine=1, res=1)
    for i in range(2):
        k.lathe([(.015, 0), (.014, .013), (.011, .016), (0, .016)], (.035 + i * .038, .012, 0), PLASTIC.of("3a3e44"), (90, 0, 0), sides=14, fine=2)
    for i in range(6):
        k.box((.015, .008, .004), (-.065 + i * .026, -.024, .001), RED if i == 0 else PLASTIC.of("40444a"), bevel=.002, fine=1)
    k.box((.045, .075, .030), (.135, .0, -.005), PLASTIC.of("202225"), (0, 0, -6), bevel=.010)
    for i in range(4):
        k.box((.028, .003, .002), (.136, -.018 + i * .008, .0105), BLACK, (0, 0, -6), bevel=0, fine=1)
    if k.lod == 0:
        k.tube([(.128 - t * .10 + math.cos(t * 95) * .007, -.040 - .06 * math.sin(t * math.pi) + math.sin(t * 95) * .007, .004) for t in [i / 110 for i in range(111)]], .0026, RUBBER, 4)


@model("helm", "gas_tank", 2)
def gas_tank(k, n):
    """Red plastic, .52 x .24 x .30, with a primer bulb on its hose."""
    c = PLASTIC.of(("b01a12", "a02a18")[n])
    k.soft((.52, .225, .30), (0, .115, 0), c, puff=.10, round_=.30, n=8)
    for i in range(3):
        k.box((.40, .012, .312), (0, .055 + i * .05, 0), c.shade(.85), bevel=.005, fine=1)
    k.tube([(-.13, .22, 0), (-.12, .27, 0), (.0, .28, 0), (.05, .27, 0), (.06, .22, 0)], .014, c.shade(.9), 8)
    k.lathe([(.040, 0), (.040, .032), (.034, .037), (0, .037)], (.16, .225, 0), BLACK, sides=20)
    for i in range(12):
        k.box((.005, .028, .007), (.16 + math.cos(i * TAU / 12) * .040, .241, math.sin(i * TAU / 12) * .040), BLACK, (0, -math.degrees(i * TAU / 12), 0), bevel=0, fine=1)
    k.cyl(.012, .03, (-.19, .235, .05), BRASS, sides=8, fine=1)
    k.tube([(-.19, .245, .05), (-.24, .27, .10), (-.25, .16, .19), (-.12, .03, .21), (.05, .02, .20)], .009, RUBBER, 7)
    k.lathe([(.009, -.05), (.024, -.035), (.027, 0), (.024, .035), (.009, .05)], (-.02, .028, .208), RUBBER, (0, 0, 90), sides=12, fine=1)
    k.box((.17, .085, .002), (-.10, .115, -.158), PAPER.of("e8c820"), bevel=0, fine=2)
    k.text("GASOLINE", .022, (-.10, .13, -.160), BLACK, (0, 180, 0), font=HEAVY, depth=0, fine=1, res=1)
    k.text("6.6 GALLONS", .012, (-.10, .095, -.160), BLACK, (0, 180, 0), font=SANS, depth=0, fine=1, res=1)
    k.text("MIX 50:1", .035, (.02, .185, -.146), Mat("paper", "e8e8e0"), (14, 180, 3), font="C:/Windows/Fonts/segoepr.ttf", depth=0, fine=1, res=1)


@model("helm", "crab_pot", 2)
def crab_pot(k, n):
    """Round, .66 across, iron wrapped in rubber with steel mesh, a float and its line on top; 1 has somebody home."""
    iron, mesh = RUBBER.of("222426"), STEEL.of("8c8a80")
    for y in (-.13, .13):
        k.tube([(math.cos(a) * .33, y, math.sin(a) * .33) for a in [TAU * j / 24 for j in range(24)]], .011, iron, 7, close=True)
    k.tube([(math.cos(a) * .10, .13, math.sin(a) * .10) for a in [TAU * j / 12 for j in range(12)]], .007, iron, 6, close=True, fine=2)
    for j in range(8):
        a = TAU * j / 8
        rod(k, (math.cos(a) * .33, -.13, math.sin(a) * .33), (math.cos(a) * .33, .13, math.sin(a) * .33), .009, iron, 6)
        rod(k, (math.cos(a) * .33, -.13, math.sin(a) * .33), (0, -.13, 0), .007, iron, 5, fine=2)
    m = (30, 14, 0)[k.lod]
    for j in range(m):                                # the mesh: around the side, and top and bottom
        a, b = TAU * j / m, TAU * (j + 3) / m
        k.tube([(math.cos(a) * .328, -.13, math.sin(a) * .328), (math.cos((a + b) / 2) * .333, 0, math.sin((a + b) / 2) * .333), (math.cos(b) * .328, .13, math.sin(b) * .328)], .0016, mesh, 3)
        k.tube([(math.cos(b) * .328, -.13, math.sin(b) * .328), (math.cos((a + b) / 2) * .333, 0, math.sin((a + b) / 2) * .333), (math.cos(a) * .328, .13, math.sin(a) * .328)], .0016, mesh, 3)
    for j in range((9, 5, 0)[k.lod]):
        g = (9, 5, 1)[k.lod]
        u = (j + .5) / g * 2 - 1
        l = math.sqrt(1 - u * u) * .325
        for y in (-.132, .132):
            rod(k, (u * .325, y, -l), (u * .325, y, l), .0016, mesh, 3)
            rod(k, (-l, y, u * .325), (l, y, u * .325), .0016, mesh, 3)
    for s in (-1, 1):                                 # the doors they come in by
        k.tube([(s * .325, .05, -.09), (s * .20, .04, -.075), (s * .20, .04, .075), (s * .325, .05, .09)], .005, STEEL, 5, fine=1)
        k.box((.12, .003, .16), (s * .265, -.05, 0), mesh, (0, 0, s * -24), bevel=0, fine=2)
    k.box((.12, .05, .08), (0, -.10, 0), PLASTIC.of("e8e8e0"), bevel=.01, fine=1)
    c = PLASTIC.of(("e8581c", "d8c81c")[n])
    k.lathe([(0, -.13), (.035, -.13), (.070, -.095), (.076, 0), (.070, .095), (.035, .13), (0, .13)], (.05, .215, .02), c, (0, 25, 80), sides=18)
    k.lathe([(.0765, -.025), (.0770, .025)], (.05, .215, .02), WHITE, (0, 25, 80), sides=18, fine=1)
    k.text(("WDF 4471", "K. OLSEN")[n], .019, (.045, .293, .02), BLACK, (-90, 25, 0), font=SANS, depth=0, fine=1, res=1)
    rope = FABRIC.of(("c8b888", "3a7a8a")[n])
    for i in range(5):
        r = .13 - i * .010
        k.tube([(-.10 + math.cos(a) * r, .148 + i * .010, -.05 + math.sin(a) * r) for a in [TAU * j / 16 + i for j in range(16)]], .0055, rope.shade(.9 + .05 * i), 5, close=True, fine=1 if i else 2)
    if n == 1:
        shell = Mat("ceramic", "8a4a26")
        for x, z, a in ((.12, .10, 20), (-.14, .12, 130)):
            k.push((x, -.10, z), (0, a, 0))
            k.ball(.075, (0, .012, 0), shell, 12, squash=(1.15, .32, .72))
            for s in (-1, 1):
                for i in range(4):
                    k.tube([(s * .06, .01, -.02 + i * .018), (s * .105, .035, -.035 + i * .026), (s * .135, -.012, -.05 + i * .034)], [.007, .005, .002], shell, 4, fine=1)
                k.tube([(s * .06, .01, -.04), (s * .095, .018, -.075), (s * .05, .015, -.105)], [.009, .012, .003], shell.shade(1.2), 5, fine=1)
            k.pop()


@model("helm", "cleat", 1)
def cleat(k, n):
    """On the rail, along z."""
    k.box((.034, .005, .085), (0, .0025, 0), CHROME, bevel=.002)
    for s in (-1, 1):
        k.lathe([(.013, 0), (.008, .010), (.008, .024), (.012, .034)], (0, .004, s * .024), CHROME, sides=12)
        k.screw((0, .006, s * .036), .005, turn=(0, 0, 0))
    k.tube([(0, .044, -.085), (0, .042, -.070), (0, .038, -.025), (0, .038, .025), (0, .042, .070), (0, .044, .085)], [.004, .0075, .010, .010, .0075, .004], CHROME, 10)


@model("helm", "line", 2)
def line(k, n):
    """The line for the dock, coiled flat like somebody cares, or thrown down."""
    c = FABRIC.of(("d8ccaa", "e8e8e4")[n])
    if n == 0:
        g = (150, 60, 24)[k.lod]
        k.tube([(math.cos(t * 7 * TAU) * (.020 + .125 * t), .007, math.sin(t * 7 * TAU) * (.020 + .125 * t)) for t in [i / g for i in range(g + 1)]] + [(.17, .008, .05), (.26, .008, .09)], .0085, c, 6)
    else:
        g = (120, 50, 24)[k.lod]
        k.tube([(math.cos(t * 6 * TAU) * (.11 + .02 * math.sin(t * 23)) + .02 * math.sin(t * 9), .008 + .030 * t + .008 * math.sin(t * 31), math.sin(t * 6 * TAU) * (.085 + .02 * math.sin(t * 17))) for t in [i / g for i in range(g + 1)]] + [(.16, .012, .06), (.24, .009, -.02)], .009, c, 6)
        for i in range(3):
            k.cyl(.0105, .012, (.17 + i * .025, .0115, .05 - i * .024), PLASTIC.of("1c4a9a"), (90, 46, 0), sides=8, bevel=0, fine=1)


@model("helm", "fender", 2)
def fender(k, n):
    """Hangs over the side, its middle at 0, eyes top and bottom, the line up to the rail at (-.09, .31)."""
    c = Mat("vinyl", ("dcdcd6", "c8481c")[n])
    k.lathe([(.012, -.185), (.024, -.175), (.024, -.160), (.046, -.145), (.058, -.115), (.058, .115), (.046, .145), (.024, .160), (.024, .175), (.012, .185)], (0, 0, 0), c, sides=20, angle=50)
    for i in range(10):                               # molded ribs
        a = TAU * i / 10
        k.box((.006, .20, .006), (math.cos(a) * .058, 0, math.sin(a) * .058), c.shade(.93), (0, -math.degrees(a), 0), bevel=.002, fine=1)
    k.lathe([(.0588, -.06), (.0592, -.02)], (0, 0, 0), Mat("vinyl", "3a4438"), sides=20, fine=1)          # what docks leave on it
    k.tube([(0, .165, 0), (.012, .20, 0), (0, .215, 0), (-.03, .27, 0), (-.09, .312, 0)], .006, FABRIC.of("e0d8c0"), 6)
    k.ball(.014, (0, .205, 0), FABRIC.of("e0d8c0"), 8, fine=1)


@model("helm", "life_ring", 1)
def life_ring(k, n):
    """Flat against a wall, its face to +x, .40 across the middle of the ring."""
    k.push((0, 0, 0), (0, 90, 0))
    g = (32, 18, 12)[k.lod]
    k.tube([(math.cos(TAU * i / g) * .20, math.sin(TAU * i / g) * .20, 0) for i in range(g)], .045, PLASTIC.of("d83c14"), 10, close=True)
    for i in range(4):
        a = TAU * (i + .5) / 4
        k.push((math.cos(a) * .20, math.sin(a) * .20, 0), (0, 0, math.degrees(a)))
        k.cyl(.0475, .055, (0, 0, 0), Mat("vinyl", "e8e8e2"), sides=12, bevel=.004)
        k.pop()
    k.tube([(math.cos(TAU * i / 32) * (.249 + .014 * (i % 8 not in (3, 4, 5))), math.sin(TAU * i / 32) * (.249 + .014 * (i % 8 not in (3, 4, 5))), .004) for i in range(32)], .005, FABRIC.of("e8e4d8"), 5, close=True, fine=1)
    k.text("COASTAL", .026, (0, .200, .0455), WHITE, font=HEAVY, depth=0, fine=1, res=1, width=.15)
    k.text("PATROL", .026, (0, -.200, .0455), WHITE, font=HEAVY, depth=0, fine=1, res=1, width=.13)
    k.pop()


@model("helm", "radome", 1)
def radome(k, n):
    """The radar in its tub, .54 across, its foot at 0."""
    k.lathe([(.16, 0), (.18, .015), (.25, .030), (.268, .050), (.270, .125), (.255, .165), (.20, .195), (.10, .208), (0, .210)], (0, 0, 0), PLASTIC.of("dcdcd6"), sides=32, angle=50)
    k.lathe([(.2705, .078), (.2715, .086)], (0, 0, 0), BLACK, sides=32, fine=1)
    k.lathe([(.2705, .096), (.2712, .118)], (0, 0, 0), PAINT.of("1c3a6a"), sides=32, fine=2)
    k.text("SOUNDLINE", .018, (0, .098, .2722), WHITE, font=HEAVY, depth=0, fine=1, res=1)
    for i in range(4):
        a = TAU * (i + .5) / 4
        k.cyl(.014, .02, (math.cos(a) * .19, .005, math.sin(a) * .19), ZINC, sides=8, fine=1)


@model("helm", "searchlight", 1)
def searchlight(k, n):
    """Looks forward, -z; its foot at 0."""
    k.lathe([(.060, 0), (.060, .012), (.034, .022), (.030, .070), (0, .070)], (0, 0, 0), BLACK, sides=18)
    for s in (-1, 1):
        k.tube([(0, .070, 0), (s * .080, .085, 0), (s * .105, .125, 0), (s * .105, .170, 0)], .010, BLACK, 7)
        k.lathe([(0, 0), (.018, 0), (.018, .014), (0, .014)], (s * .100, .170, 0), BLACK, (0, 0, -90 * s), sides=10, fine=1)
    k.lathe([(0, .10), (.040, .095), (.075, .055), (.088, 0), (.092, -.050), (.092, -.062), (.084, -.062), (.082, -.050)], (0, .170, 0), CHROME, (-90, 180, 0), sides=26)
    k.lathe([(0, 0), (.084, 0), (.084, .003), (0, .004)], (0, .170, -.056), glow("c8d4dc", .25), (-90, 0, 0), sides=24)
    for i in range(3):
        k.box((.16, .003, .004), (0, .135 + i * .035, -.064), CHROME, bevel=0, fine=1)
    k.tube([(0, .17, .098), (0, .10, .10), (.02, .02, .06)], .006, RUBBER, 6, fine=1)


@model("helm", "oar", 2)
def oar(k, n):
    """Along x, the lock at 0: the grip at -.51, the end of the blade at 1.78. Spruce, a leather collar, a painted tip ("a")."""
    w = WOOD.of(("b07a44", "a06a3a")[n])
    k.lathe([(0, -.51), (.013, -.508), (.0175, -.49), (.0165, -.42), (.018, -.385), (.024, -.375), (.0245, -.10), (.0235, .5), (.0205, 1.10), (.017, 1.30)], (0, 0, 0), w, (0, 0, -90), sides=14, angle=60)
    k.lathe([(.0172, -.50), (.0182, -.49), (.0172, -.42)], (0, 0, 0), RAW.of("c8a87a"), (0, 0, -90), sides=12, fine=1)
    k.lathe([(.0285, -.10), (.0290, .10)], (0, 0, 0), Mat("leather", "4a2a18"), (0, 0, -90), sides=14)
    k.lathe([(.029, -.108), (.041, -.106), (.041, -.092), (.029, -.090)], (0, 0, 0), Mat("leather", "38200f"), (0, 0, -90), sides=14)
    for i in range(11):
        k.ball(.0028, (-.09 + i * .018, .029, 0), BRASS, 5, fine=1)
    g = (12, 7, 5)[k.lod]
    for tip in (0, 1):                                # the blade: a rib down the middle, thin at the edges, a little spooned
        a0, a1 = ((1.22, 1.655), (1.655, 1.78))[tip]
        rings = []
        for i in range(g + 1):
            x = a0 + (a1 - a0) * i / g
            t = (x - 1.22) / .56
            h = .018 + .060 * min(t * 2.6, 1) ** .7 - (.010 * max(t - .93, 0) / .07)
            bow = .020 * t * t
            r = .015 * (1 - t) + .004
            rings.append([(x, -h, bow - .002), (x, 0, bow - r), (x, h, bow - .002), (x, h, bow + .002), (x, 0, bow + r), (x, -h, bow + .002)])
        k.loft(rings, w if tip == 0 else Mat("paint", (1, 1, 1), "a"), angle=50)
    k.box((.012, .158, .012), (1.774, 0, .020), Mat("steel", "b87a4a"), bevel=.003, fine=1)       # copper on the end


@model("helm", "oarlock", 1)
def oarlock(k, n):
    """The horns that hold an oar, turning in a socket on the rail; the oar's middle at 0."""
    b = BRASS
    k.box((.050, .022, .17), (-.01, -.055, 0), WOOD.of("a8703c"), bevel=.006)
    k.box((.034, .005, .095), (-.01, -.042, 0), b, bevel=.002)
    for s in (-1, 1):
        k.screw((-.01, -.039, s * .036), .005, b, (0, 0, 0))
    k.cyl(.008, .05, (0, -.045, 0), b, sides=10)
    k.tube([(0, .040, -.036), (0, .026, -.040), (0, -.006, -.036), (0, -.026, -.018), (0, -.031, 0), (0, -.026, .018), (0, -.006, .036), (0, .026, .040), (0, .040, .036)], [.006, .007, .0075, .008, .009, .008, .0075, .007, .006], b, 9)


@model("helm", "bailer", 1)
def bailer(k, n):
    """A bleach jug with its bottom cut off, on a string."""
    p = PLASTIC.of("d8dcd8")
    k.push((0, .062, 0), (78, 30, 0))
    k.lathe([(.075, -.10), (.078, -.06), (.078, .06), (.060, .10), (.026, .125), (.026, .145), (0, .145)], (0, 0, 0), p, sides=20, angle=50)
    k.lathe([(.073, .06), (.073, -.10), (.075, -.10)], (0, 0, 0), p.shade(.7), sides=20, angle=50)
    k.cyl(.029, .022, (0, .142, 0), PLASTIC.of("1c4a9a"), sides=16, fine=2)
    k.tube([(0, .10, .055), (0, .10, .105), (0, .02, .115), (0, -.02, .078)], .012, p, 7)
    k.box((.09, .075, .001), (0, 0, -.0785), PAPER.of("2a6ab8"), bevel=0, fine=1)
    k.text("BRITE", .024, (0, .005, -.080), WHITE, (0, 180, 0), font=HEAVY, depth=0, fine=1, res=1)
    k.pop()
    k.tube([(.03, .10, .05), (.09, .03, .10), (.16, .008, .04), (.22, .008, .10)], .0025, FABRIC.of("c8b888"), 4, fine=1)


@model("helm", "swim_step", 1)
def swim_step(k, n):
    """A platform to climb out of the water on, 1.0 x .36, the ladder folded up on it. The transom is at -z."""
    k.box((1.0, .034, .36), (0, 0, 0), PLASTIC.of("d4d0c6"), bevel=.012)
    for i in range(7):
        k.box((.92, .004, .032), (0, .0185, -.145 + i * .046), WOOD.of("a8703c"), bevel=.001, fine=2)
    for s in (-1, 1):
        k.tube([(s * .40, -.01, -.17), (s * .40, -.16, -.15), (s * .40, -.03, .10)], .012, CHROME, 7)
        k.tube([(.22 + s * .11, .035, -.13), (.22 + s * .11, .045, .12), (.22 + s * .10, .040, .15)], .011, CHROME, 8)
    for i in range(3):
        k.cyl(.013, .22, (.22, .042, -.09 + i * .09), CHROME, (0, 0, 90), sides=8)
        k.box((.17, .006, .024), (.22, .054, -.09 + i * .09), BLACK, bevel=.002, fine=1)
