"""Tools, gadgets, toys and sports gear: what lies on a workbench, in a trunk, on a pawnbroker's shelf. Lying or standing at the origin,
in the order of docs/assets/wishlist.txt."""
import math

from kit import BAG, CARD, CARPET, CAST, CHROME, FABRIC, FOAM, GLASS, GRIP, LEATHER, PAINT, PAPER, PLASTIC, RAW, RUBBER, RUST, STEEL, VINYL, WOOD, ZINC, Mat, glow
from . import model

F = "C:/Windows/Fonts/"
SANS, HEAVY = F + "bahnschrift.ttf", F + "impact.ttf"
BLACK = PLASTIC.of("17181a")
BRASS = Mat("chrome", "d0a040")
ASH = WOOD.of("c8995c")
TAU = math.tau


def ring(r, n=24, a0=0.0, a1=360.0, x=0.0, y=0.0):
    m = n if a1 - a0 >= 360 else n + 1
    return [(x + math.cos(math.radians(a0 + (a1 - a0) * i / n)) * r, y + math.sin(math.radians(a0 + (a1 - a0) * i / n)) * r) for i in range(m)]


def flat(k, outline, thick, y, mat, bevel=.002, fine=0, turn=0):
    """A shape cut from plate lying on the ground: x right, the outline's y away from us. y = its underside."""
    k.push((0, y + thick / 2, 0), (-90, 0, 0))
    k.push((0, 0, 0), (0, 0, turn))
    k.cut(outline, thick, (0, 0, 0), mat, bevel=bevel, fine=fine)
    k.pop()
    k.pop()


def rod(k, a, b, r, mat, sides=12, r2=None, fine=0):
    k.tube([a, b], r if r2 is None else [r, r2], mat, sides, fine=fine)


def handle(k, x0, x1, r, mat, y=None, swell=1.15, z=0):
    """A turned wooden or rubber handle along x."""
    y = r if y is None else y
    n = 7
    k.tube([(x0 + (x1 - x0) * i / n, y, z) for i in range(n + 1)], [r * q for q in (.80, 1.0, swell, swell * .98, .92, .88, .95, .85)], mat, 12)


def screwdriver(k, x, z, turn, color, phillips):
    k.push((x, 0, z), (0, turn, 0))
    k.lathe([(0, -.050), (.010, -.050), (.0145, -.042), (.0155, 0), (.0125, .032), (.0145, .048), (.009, .055), (0, .055)], (0, .0155, 0), PLASTIC.of(color), (0, 0, -90), 8, angle=20)
    rod(k, (.055, .0155, 0), (.165, .0155, 0), .0035, CHROME, 8)
    if phillips:
        rod(k, (.165, .0155, 0), (.175, .0155, 0), .0035, CHROME, 6, .001)
    else:
        k.box((.012, .0016, .008), (.169, .0155, 0), CHROME, bevel=0, fine=1)
    k.pop()


@model("items", "tool", 17)
def tool(k, n):
    r = k.r
    if n == 0:                                        # hammer
        handle(k, -.17, .13, .0135, ASH, .018)
        k.tube([(-.172, .018, 0), (-.06, .018, 0)], [.0155, .0145], RUBBER.of("2a4a7a"), 12, fine=2)
        k.push((.145, .018, 0))
        k.box((.028, .030, .045), (0, 0, .0), STEEL, bevel=.004)
        k.cyl(.0145, .026, (0, 0, .040), STEEL, (90, 0, 0), sides=16, bevel=.003)
        for s in (-1, 1):
            k.tube([(s * .004, .0, -.018), (s * .007, .003, -.045), (s * .011, .012, -.072), (s * .013, .024, -.086)], [.010, .0085, .006, .003], STEEL, 8, flat=.8)
        k.pop()
    elif n == 1:                                      # wrench, adjustable
        flat(k, [(-.13, -.010), (.05, -.0135), (.05, .0135), (-.13, .010)] + ring(.014, 8, 100, 260, -.13, 0)[1:-1], .009, .002, CHROME, .003)
        flat(k, [(.045, -.016), (.075, -.036), (.102, -.034), (.108, -.018), (.080, -.012), (.078, .004), (.066, .024), (.045, .016)], .014, 0, CHROME, .003)
        flat(k, [(.082, .003), (.112, -.003), (.116, .012), (.090, .030), (.072, .028)], .012, .001, CHROME, .002)
        k.cyl(.0065, .016, (.066, .008, -.010), STEEL, (90, 0, 0), sides=10, bevel=.001, fine=2)
        flat(k, ring(.0065, 10, x=-.128), .0002, .0112, BLACK, 0, 2)
    elif n == 2:                                      # screwdrivers
        screwdriver(k, 0, 0, 0, "c83a24", False)
        screwdriver(k, .02, .045, 14, "2a5a9a", True)
        screwdriver(k, -.02, -.040, -8, "d8a020", False)
    elif n == 3:                                      # pliers
        for s in (-1, 1):
            k.tube([(.018, .008, s * -.004), (-.02, .008, s * .011), (-.09, .008, s * .024), (-.155, .008, s * .020)], [.0075, .0085, .0095, .0075], RUBBER.of("b82a20"), 10, flat=.75)
            flat(k, [(.012, s * -.010), (.012, s * .012), (.030, s * .014), (.072, s * .007), (.076, s * .0008), (.030, s * .0008)][::s], .012, .002, STEEL, .002)
        k.cyl(.0095, .017, (.020, .0085, 0), STEEL, sides=16, bevel=.002)
        for i in range(6):
            k.box((.0014, .0125, .012), (.040 + i * .006, .008, 0), STEEL.shade(.4), bevel=0, fine=1)
    elif n == 4:                                      # bolt cutters
        for s in (-1, 1):
            k.tube([(.06, .016, s * .010), (.02, .016, s * .020), (-.10, .016, s * .040), (-.38, .016, s * .075)], .0115, PAINT.of("b82018"), 10)
            k.cyl(.0165, .12, (-.35, .016, s * .0714), RUBBER, (0, s * 7 + 90, 90), sides=12, bevel=.003)
            flat(k, [(.055, s * .002), (.050, s * .024), (.080, s * .030), (.112, s * .022), (.150, s * .010), (.158, s * .0010), (.120, s * .0010)][::s], .014, .009, STEEL.shade(.7), .003)
            k.cyl(.008, .026, (.066, .016, s * .017), CHROME, sides=6, bevel=.001)
        flat(k, [(.05, -.026), (.09, -.026), (.09, .026), (.05, .026)], .004, .024, STEEL, .001)
    elif n == 5:                                      # crowbar
        k.tube([(-.30, .010, 0), (-.27, .012, 0), (-.20, .010, 0), (.24, .010, 0), (.30, .010, -.012), (.325, .010, -.045), (.305, .010, -.080), (.270, .010, -.088)], [.006, .010, .0105, .0105, .0105, .010, .009, .005], PAINT.of("1d3f7a"), 6, flat=1)
        for s in (-1, 1):
            k.box((.050, .005, .009), (-.318, .010, s * .0065), STEEL, (0, s * -5, 0), bevel=.001)
            k.box((.032, .005, .009), (.250, .010, -.088 + s * .0065), STEEL, (0, 12 + s * -5, 0), bevel=.001, fine=2)
    elif n == 6:                                      # hand saw
        flat(k, [(-.16, -.045), (.36, -.012), (.36, .020), (-.16, .050)], .0016, .010, STEEL, 0)
        if k.lod == 0:
            for i in range(62):
                x = -.155 + i * .0083
                yb = -.045 + (x + .16) * .0635
                flat(k, [(x, yb + .001), (x + .0040, yb - .0055), (x + .0080, yb + .001)], .0014, .0101, STEEL, 0)
        k.push((-.20, .0108, 0), (-90, 0, 0))
        for z in (-.0075, .0075):
            k.cut([(-.075, -.065), (-.030, -.070), (.030, -.045), (.055, -.030), (.075, .020), (.055, .052), (.015, .055), (-.012, .040), (-.018, .064), (-.052, .075), (-.070, .060), (-.052, .020), (-.058, -.025), (-.085, -.045)], .010, (0, 0, z), ASH, bevel=.003)
        k.cut([(-.030, -.036), (.004, -.030), (.012, .010), (.0, .026), (-.022, .024), (-.034, -.004)], .0265, (0, 0, 0), BLACK.shade(.4), bevel=0, fine=2)
        k.pop()
        for x, z in ((-.158, .020), (-.150, -.018), (-.172, -.0)):
            k.cyl(.0055, .029, (x, .0108, z), BRASS, sides=10, bevel=.001, fine=2)
    elif n == 7:                                      # cordless drill, standing on its battery
        body = PLASTIC.of("d8901c")
        k.box((.115, .042, .072), (-.02, .021, 0), BLACK, bevel=.006)
        k.box((.090, .014, .060), (-.02, .049, 0), body, bevel=.004)
        k.loft([[(x + math.cos(a) * rx, y, math.sin(a) * rz) for a in [TAU * i / 12 for i in range(12)]][::-1] for x, y, rx, rz in ((-.018, .050, .024, .019), (-.022, .085, .020, .0165), (-.028, .130, .021, .0170), (-.030, .165, .026, .019))], BLACK)
        k.push((0, .180, 0), (0, 0, -90))
        k.lathe([(0, -.085), (.022, -.085), (.029, -.076), (.031, -.02), (.031, .035), (.027, .050), (.027, .058)], (0, 0, 0), body, sides=20)
        k.lathe([(.024, .058), (.025, .064), (.024, .086), (.014, .108), (.006, .110)], (0, 0, 0), BLACK, sides=18)
        k.cyl(.0032, .055, (0, .135, 0), STEEL, sides=8, bevel=0)
        k.pop()
        for i in range(5):
            k.box((.0025, .004, .040), (-.060 + i * .007, .207, 0), BLACK, bevel=0, fine=1)
        k.box((.012, .026, .013), (.0, .150, 0), BLACK.shade(1.8), (0, 0, -8), bevel=.004, fine=2)
        k.text("TORVALD 18V", .013, (-.025, .183, .0312), PAINT.of("f0ece0"), font=HEAVY, depth=.0008, fine=1)
        k.box((.030, .006, .002), (-.02, .022, .0365), glow("50ff70", .6), bevel=0, fine=1)
    elif n == 8:                                      # angle grinder
        k.tube([(-.16, .034, 0), (-.13, .034, 0), (.02, .034, 0), (.05, .034, 0)], [.026, .031, .030, .034], PLASTIC.of("1f6a5a"), 14)
        k.box((.062, .052, .056), (.080, .034, 0), CAST, bevel=.010)
        k.cyl(.055, .003, (.090, .0015 + .002, 0), Mat("concrete", "5a4a3a"), sides=28, bevel=0)
        k.cyl(.011, .008, (.090, .006, 0), CHROME, sides=6, bevel=.001)
        k.cut(ring(.062, 14, 75, 285, 0, 0) + [(0, 0)], .020, (.090, .012, 0), STEEL.shade(.7), (-90, 0, 0), bevel=.002)
        rod(k, (.080, .040, -.028), (.080, .046, -.135), .0145, RUBBER, 12)
        k.tube([(-.16, .034, 0), (-.21, .022, .004), (-.25, .005, .03), (-.22, .005, .09), (-.12, .005, .11)], .004, RUBBER, 6)
        k.box((.05, .010, .018), (-.08, .063, 0), BLACK, bevel=.003, fine=2)
    elif n == 9:                                      # tape measure
        k.push((0, .035, 0))
        k.cut([(-.036, -.035), (.036, -.035), (.036, .010)] + ring(.030, 6, 0, 90, .006, .005)[1:] + ring(.026, 6, 90, 180, -.010, .009)[0:], .034, (0, 0, 0), PLASTIC.of("e8b81c"), bevel=.005)
        k.cyl(.021, .0365, (-.002, .002, 0), BLACK, (90, 0, 0), sides=22, bevel=.002, fine=2)
        k.text("25 FT", .012, (-.002, -.002, .0186), PAINT.of("f0ece0"), font=HEAVY, depth=.0004, fine=1)
        k.box((.075, .0008, .020), (.070, -.031, 0), PAINT.of("f0d040"), bevel=0)
        for i in range(12):
            k.box((.0006, .0004, .012 if i % 4 == 0 else .007), (.040 + i * .006, -.0304, .004), BLACK, bevel=0, fine=1)
        k.box((.002, .012, .020), (.108, -.029, 0), STEEL, bevel=0)
        k.pop()
    elif n == 10:                                     # utility knife
        k.tube([(-.08, .010, .002), (-.03, .010, 0), (.03, .010, 0), (.060, .010, .003)], [.010, .0125, .0115, .008], PAINT.of("a82a20"), 10, flat=.75)
        flat(k, [(.058, -.007), (.092, -.007), (.074, .009), (.058, .009)], .0008, .0098, CHROME, 0)
        k.box((.018, .004, .008), (.022, .0205, 0), BLACK, bevel=.001, fine=2)
        for i in range(4):
            k.box((.0015, .0015, .008), (.016 + i * .004, .0228, 0), BLACK.shade(.4), bevel=0, fine=1)
    elif n in (11, 13):                               # axe, hatchet
        q = 1.0 if n == 11 else .52
        k.tube([(-.40 * q, .017, .016), (-.36 * q, .017, .006), (-.10 * q, .017, -.002), (.20 * q, .017, .004), (.40 * q, .017, 0)], [.019, .0165, .0150, .0155, .0165], ASH if n == 11 else WOOD.of("7a4a26"), 12, flat=.78)
        s = 1.0 if n == 11 else .74
        k.push((.365 * q, .017, 0), (0, 0, 0), s)
        k.loft([[(x0, -h, z), (x1, -h, z), (x1, h, z), (x0, h, z)] for z, x0, x1, h in ((-.045, -.026, .026, .017), (.0, -.027, .027, .019), (.045, -.030, .032, .010), (.110, -.052, .050, .0008))], STEEL.shade(.7) if n == 11 else PAINT.of("a02018"), at=(0, 0, 0))
        k.box((.104, .0022, .014), (-.001, 0, .104), CHROME, bevel=0, fine=2)
        k.pop()
    elif n == 12:                                     # shovel
        k.tube([(-.62, .030, 0), (.18, .030, 0), (.30, .022, 0)], [.0165, .0165, .015], ASH, 12)
        for s in (-1, 1):
            k.tube([(-.62, .030, 0), (-.67, .030, s * .045), (-.745, .030, s * .050)], .010, STEEL, 8)
        rod(k, (-.745, .030, -.055), (-.745, .030, .055), .0135, WOOD.of("6a4022"), 12)
        k.sheet(.30, .23, lambda x, z: .004 + .024 * z * z + .012 * max(-x, 0), (.43, 0, 0), STEEL.shade(.55), (0, 0, 0), nx=12, nz=10, both=True)
        flat(k, [(.57, -.112), (.62, -.075), (.665, 0), (.62, .075), (.57, .112)], .002, .010, STEEL.shade(.55), 0)
        k.tube([(.20, .034, 0), (.34, .020, 0)], [.019, .012], STEEL.shade(.5), 10)
    elif n == 14:                                     # sledge
        k.tube([(-.42, .034, 0), (-.10, .034, 0), (.42, .034, 0)], [.0185, .0160, .0175], ASH, 12, flat=.85)
        k.box((.062, .062, .11), (.385, .034, 0), CAST, bevel=.010)
        for s in (-1, 1):
            k.cyl(.034, .038, (.385, .034, s * .070), CAST, (90, 0, 0), sides=8, bevel=.006)
    elif n == 15:                                     # socket set, open
        k.box((.34, .030, .22), (0, .015, 0), BLACK, bevel=.006)
        k.box((.32, .004, .20), (0, .031, 0), BLACK.shade(.6), bevel=.001, fine=2)
        for row in range(2):
            for i in range(10):
                q = .0065 + i * .0009 + row * .0015
                k.lathe([(q, 0), (q, .022), (q * .62, .022), (q * .62, .008), (0, .008)], (-.142 + i * .0315, .033, -.070 + row * .042), CHROME, sides=12, fine=2 if i % 2 else 0)
        k.tube([(-.135, .044, .055), (.055, .044, .055)], [.0100, .0065], CHROME, 12)
        k.cyl(.0165, .018, (.070, .044, .055), CHROME, sides=20, bevel=.003)
        for i in range(3):
            rod(k, (.10, .040, .026 + i * .024), (.15, .040, .026 + i * .024), .005, CHROME, 8, fine=2)
        k.push((0, .030, -.110), (-68, 0, 0))
        k.box((.34, .022, .22), (0, 0, -.110), BLACK, bevel=.006)
        k.text("TORVALD", .030, (0, .0118, -.110), PAINT.of("d8901c"), (-90, 0, 0), font=HEAVY, depth=.001, fine=2)
        k.pop()
    else:                                             # propane torch
        k.lathe([(0, 0), (.032, 0), (.035, .006), (.035, .175), (.026, .205), (.012, .214), (.012, .226)], (0, 0, 0), PAINT.of("2456a8"), sides=22)
        k.box((.050, .060, .001), (0, .10, .0350), PAINT.of("f0ece0"), bevel=0, fine=2)
        k.text("PROPANE", .012, (0, .108, .0362), PAINT.of("b82018"), font=HEAVY, depth=0, fine=1)
        k.cyl(.013, .030, (0, .238, 0), BRASS, sides=12, bevel=.002)
        k.cyl(.011, .016, (0, .240, .020), BLACK, (90, 0, 0), sides=10, bevel=.002, fine=2)
        k.tube([(0, .250, 0), (0, .275, .0), (.018, .298, 0), (.060, .315, 0)], .0055, BRASS, 8)
        k.lathe([(.007, 0), (.011, .010), (.011, .055), (.009, .055), (.008, .010)], (.058, .314, 0), STEEL, (0, 0, -70), 14)


@model("items", "flashlight", 3)
def flashlight(k, n):
    if n < 2:
        skin = Mat("grip", "1c1d20") if n == 0 else PLASTIC.of("d8b01c")
        rr = .019 if n == 0 else .022
        k.push((0, .026, 0), (0, 0, -90))
        k.lathe([(0, -.13), (rr * .9, -.13), (rr, -.124), (rr, .055), (rr + .002, .070), (.026, .095), (.026, .118), (.023, .118), (.012, .100), (0, .100)], (0, 0, 0), skin, sides=22)
        k.cyl(.0225, .002, (0, .114, 0), GLASS, sides=20, bevel=0)
        k.ball(.006, (0, .104, 0), glow("fff4d8", .8), 8, fine=2)
        for i in range(7):
            k.cyl(rr + .0008, .003, (0, -.10 + i * .009, 0), skin.shade(.6), sides=20, bevel=0, fine=1)
        k.pop()
        k.box((.014, .006, .010), (.045, .026 + rr, 0), RUBBER if n == 0 else PAINT.of("b82018"), bevel=.002, fine=2)
    else:
        k.box((.062, .040, .034), (0, .020, .040), BLACK, bevel=.007)
        k.cyl(.0165, .006, (0, .021, .058), CHROME, (90, 0, 0), sides=20, bevel=.001)
        k.cyl(.0140, .001, (0, .021, .0615), glow("f0f6ff", .5), (90, 0, 0), sides=16, bevel=0)
        k.tube([(math.cos(a) * .085, .014, math.sin(a) * .080 - .035) for a in [math.radians(-240 + 300 * i / 14) for i in range(15)]], .013, FABRIC.of("c83a20"), 6, flat=.22)


@model("items", "radio_hand", 4)
def radio_hand(k, n):
    col = ["17181a", "d8b01c", "2a2c30", "e8e4d8"][n]
    h = [.125, .105, .135, .140][n]
    w = [.058, .056, .070, .066][n]
    m = PLASTIC.of(col)
    k.soft((w, h, .034), (0, h / 2, 0), m, puff=.05, round_=.30, n=6)
    k.tube([(-w * .30, h - .005, 0), (-w * .30, h + .02, 0), (-w * .30, h + (.13 if n != 1 else .05), 0)], [.0065, .0055, .0035], RUBBER, 8)
    for i in range(2 if n != 1 else 1):
        k.cyl(.0075, .014, (w * (.08 + i * .27), h + .006, 0), BLACK.shade(1.4), sides=12, bevel=.002)
    k.box((w * .68, h * .20, .002), (0, h * .74, .0172), glow(["ff9a30", "90b060", "40c8ff", "80d0a0"][n], .55), bevel=0)
    k.text(["TAC 2", "CH 14", "460.225", "CH 16"][n], h * .075, (0, h * .74, .0185), BLACK, font=SANS, depth=0, fine=1)
    for r in range(5):
        k.box((w * .55, .0022, .0015), (0, h * .16 + r * .0055, .0172), BLACK.shade(.4), bevel=0, fine=2)
    for r in range(3):
        for c in range(3):
            k.box((.010, .006, .003), ((c - 1) * .0145, h * .56 - r * .010, .0178), BLACK.shade(2.2) if n else m.shade(2.5), bevel=.001, fine=1)
    k.box((.007, h * .24, .014), (-w / 2 - .001, h * .62, 0), RUBBER, bevel=.002, fine=2)
    k.box((w * .5, h * .42, .006), (0, h * .55, -.021), CHROME, bevel=.002, fine=2)


@model("items", "laptop", 4)
def laptop(k, n):
    skin = [Mat("steel", "8f9296"), BLACK, Mat("steel", "a8aaad"), PLASTIC.of("3a4a3a")][n]
    w, d = .33, .225
    k.box((w, .016, d), (0, .008, 0), skin, bevel=.004)
    if n == 0:
        k.box((w, .007, d), (0, .0200, 0), skin, bevel=.003)
        k.cyl(.013, .0006, (0, .0238, 0), PAINT.of("e8e8e4"), sides=20, bevel=0, fine=2)
        return
    k.box((w * .88, .0008, d * .46), (0, .0162, -d * .16), BLACK.shade(.6), bevel=0, fine=2)
    for r in range(5):
        for c in range(13):
            if r == 4 and 3 < c < 9:
                continue
            k.box((.0185, .002, .0155), (-.131 + c * .0218 + (r % 3) * .002, .0172, -.080 + r * .0190), BLACK.shade(1.25), bevel=.0006, fine=1)
    k.box((.106, .002, .0155), (0, .0172, -.004), BLACK.shade(1.25), bevel=.0006, fine=1)
    k.box((.085, .0006, .052), (0, .0163, .066), skin.shade(.8), bevel=0, fine=2)
    k.push((0, .014, -d / 2 + .003), (-18, 0, 0))
    k.box((w, .215, .007), (0, .108, 0), skin, bevel=.003)
    k.box((w - .008, .205, .001), (0, .108, .0038), BLACK.shade(.4), bevel=0)
    k.pane(w - .026, .180, (0, .112, .0046), "atm_screen" if n == 3 else "gps_screen", shine=.9 if n != 2 else .35)
    if n == 2:                                        # somebody was angry
        for i in range(9):
            a = TAU * i / 9 + k.r.uniform(-.2, .2)
            q = k.r.uniform(.04, .11)
            k.box((q, .0009, .0004), (.05 + math.cos(a) * q / 2, .13 + math.sin(a) * q / 2, .0052), PAINT.of("d8e0e4"), (0, 0, math.degrees(a)), bevel=0, fine=2)
    k.pop()
    if n == 3:                                        # one for rough hands
        for x in (-1, 1):
            for z in (-1, 1):
                k.box((.034, .026, .034), (x * (w / 2 - .010), .012, z * (d / 2 - .010)), RUBBER, bevel=.008)


@model("items", "tablet", 2)
def tablet(k, n):
    k.box((.175, .008, .245), (0, .004, 0), [BLACK, PLASTIC.of("d8d8d4")][n], bevel=.003)
    k.pane(.155, .210, (0, .0084, 0), "phone_map", (-90, 0, 0), shine=.8)
    k.cyl(.006, .0004, (0, .0083, .114), BLACK.shade(2), sides=14, bevel=0, fine=1)


@model("items", "headphones", 2)
def headphones(k, n):
    if n == 1:
        for s in (-1, 1):
            k.ball(.0085, (s * .018, .0085, 0), PLASTIC.of("e8e8e4"), 12)
            k.cyl(.0065, .004, (s * .018 + s * .008, .0085, 0), RUBBER, (0, 0, 90), sides=12, bevel=.001)
            k.tube([(s * .018, .006, .004), (s * .020, .003, .03), (s * .008, .002, .06), (0, .002, .08)], .0012, PLASTIC.of("e8e8e4"), 5)
        k.tube([(math.sin(i * .7) * .03 * (1 - i * .03), .002, .08 + i * .008) for i in range(16)], .0014, PLASTIC.of("e8e8e4"), 5)
        return
    for s in (-1, 1):
        k.push((s * .078, .046, 0), (0, 0, s * 8))
        k.lathe([(0, -.012), (.036, -.012), (.042, -.004), (.042, .008), (.038, .014)], (0, 0, 0), BLACK, (0, 0, s * -90), 24)
        k.tube([(-s * .020, math.cos(a) * .030, math.sin(a) * .030) for a in [TAU * i / 20 for i in range(20)]], .011, LEATHER.of("1c1c1d"), 10, close=True)
        k.cyl(.020, .002, (s * .014, 0, 0), CHROME, (0, 0, 90), sides=20, bevel=.0005, fine=2)
        k.pop()
    pts = [(math.cos(math.radians(a)) * .085, .075 + math.sin(math.radians(a)) * .085, 0) for a in range(-14, 195, 13)]
    k.tube(pts, .0095, LEATHER.of("1c1c1d"), 8, flat=.6)
    k.tube([(.085, .015, .01), (.10, .004, .05), (.05, .003, .09), (-.03, .003, .07), (-.01, .003, .12)], .002, RUBBER, 5)


@model("items", "game_console", 3)
def game_console(k, n):
    if n == 0:
        k.box((.27, .055, .20), (0, .030, 0), PLASTIC.of("3a3c44"), bevel=.006)
        k.box((.12, .006, .09), (0, .058, -.02), BLACK, bevel=.002)
        k.box((.27, .003, .004), (0, .036, .1005), PAINT.of("d03a28"), bevel=0, fine=2)
        for s in (-1, 1):
            k.box((.030, .014, .004), (s * .055, .020, .1015), BLACK, bevel=.002)
        k.box((.022, .008, .006), (-.105, .048, .101), PAINT.of("b82018"), bevel=.001, fine=2)
        k.text("ORCA 64", .014, (.085, .048, .1005), PAINT.of("e8e8e4"), font=HEAVY, depth=.0005, fine=1)
    elif n == 1:
        k.box((.082, .135, .024), (0, .0675, 0), PLASTIC.of("8a8a9a"), bevel=.005)
        k.box((.064, .052, .001), (0, .098, .0124), BLACK, bevel=0)
        k.box((.046, .042, .001), (0, .098, .0132), glow("8aa048", .35), bevel=0)
        k.box((.024, .008, .004), (-.021, .046, .0130), BLACK, bevel=.001)
        k.box((.008, .024, .004), (-.021, .046, .0130), BLACK, bevel=.001)
        for i in range(2):
            k.cyl(.0065, .004, (.013 + i * .017, .042 + i * .009, .0130), PAINT.of("8a2050"), (90, 0, 0), sides=14, bevel=.001)
        for i in range(5):
            k.box((.002, .014, .001), (.012 + i * .005, .014, .0122), BLACK, (0, 0, -24), bevel=0, fine=1)
    else:
        m = PLASTIC.of("4a4c56")
        k.soft((.115, .030, .060), (0, .020, 0), m, puff=.1, round_=.4, n=6)
        for s in (-1, 1):
            k.soft((.042, .032, .085), (s * .056, .019, .022), m, (0, s * 14, 0), .15, .45, n=6)
            k.cyl(.0085, .010, (s * .028, .040, .018), RUBBER, sides=14, bevel=.002)
        k.box((.022, .004, .007), (-.050, .0365, -.004), BLACK, bevel=.001)
        k.box((.007, .004, .022), (-.050, .0365, -.004), BLACK, bevel=.001)
        for i, c in enumerate(("3a8a3a", "b82018", "2456a8", "d8a820")):
            a = TAU * i / 4
            k.cyl(.0045, .004, (.050 + math.cos(a) * .010, .0365, -.004 + math.sin(a) * .010), PAINT.of(c), sides=12, bevel=.001)
        k.tube([(0, .02, -.03), (.02, .003, -.08), (.09, .003, -.09), (.10, .003, -.02), (.12, .003, .06)], .0025, RUBBER, 6)


@model("items", "handcuffs", 2)
def handcuffs(k, n):
    for s in (-1, 1):
        k.push((s * .055, .005, 0), (0, s * 20, 0))
        k.tube([(math.cos(math.radians(a)) * .034, 0, math.sin(math.radians(a)) * .031) for a in (range(0, 360, 18) if n == 1 else range(40, 330, 18))], .0042, CHROME, 8, close=n == 1, flat=1.4)
        if n == 0:
            k.tube([(.024, 0, .020), (.060, 0, .040), (.085, 0, .020), (.078, 0, -.010)], .0036, CHROME, 8, flat=1.4)
        k.box((.020, .010, .032), (-s * .034, 0, 0), CHROME, bevel=.002)
        k.cyl(.0022, .0006, (-s * .034, .0053, .004), BLACK, sides=8, bevel=0, fine=1)
        k.pop()
    for i in range(3):
        k.push(((i - 1) * .011, .005, 0), (90 if i % 2 else 0, 0, 0))
        k.tube([(math.cos(a) * .0085, math.sin(a) * .005, 0) for a in [TAU * j / 12 for j in range(12)]], .0016, CHROME, 6, close=True)
        k.pop()


@model("items", "badge", 3)
def badge(k, n):
    from .signs import SHIELD, star
    k.box((.075, .006, .100), (0, .003, 0), LEATHER.of("1a1512"), bevel=.002)
    gold = BRASS if n != 2 else CHROME
    if n == 1:
        flat(k, star(7, .034, .021), .003, .006, gold, .0008)
        flat(k, ring(.016, 20), .002, .009, PAINT.of("1c3a5a"), .0004)
    else:
        flat(k, [(x * .074, y * .074) for x, y in SHIELD], .003, .006, gold, .0008)
        flat(k, ring(.015, 20, y=.004), .002, .009, PAINT.of("1c2c4a"), .0004)
    flat(k, star(5, .010, .004, y=.004 if n != 1 else 0), .0015, .011, gold, 0, 2)
    k.text(["PORT CASCARA", "COUNTY", "STATE"][n], .0055, (0, .0094, .020 if n != 1 else .0125), BLACK, (-90, 0, 0), font=HEAVY, depth=0, fine=1)
    k.text(["4471", "118", "2093"][n], .0065, (0, .0094, .028), BLACK, (-90, 0, 0), font=HEAVY, depth=0, fine=1) if n != 1 else None


@model("items", "tape", 3)
def tape(k, n):
    c = [Mat("bag", "9a9da0"), Mat("plastic", "b08a50"), Mat("plastic", "e8c41c")][n]
    w = [.048, .048, .072][n]
    k.lathe([(.026, 0), (.055, 0), (.055, w), (.026, w)], (0, 0, 0), c, sides=30, edges=(1, 2))
    k.lathe([(.0262, w), (.0262, 0)], (0, 0, 0), CARD, sides=24)
    for i in range(3):
        k.lathe([(.034 + i * .007, w + .0002), (.0345 + i * .007, w + .0002)], (0, 0, 0), c.shade(.6), sides=24, fine=1)
    if n == 2:
        k.sheet(.16, w, lambda x, z: .001 + .004 * abs(math.sin(x * 30)), (.12, 0, .02), c, (0, 12, 0), nx=10, nz=2)
        k.text("POLICE LINE", .022, (.12, .006, .02), BLACK, (-90, 12, 0), font=HEAVY, depth=0, fine=1)


@model("items", "zip_ties", 1)
def zip_ties(k, n):
    for i in range(14):
        z = (i - 6.5) * .0042
        a = k.r.uniform(-.02, .02)
        k.box((.26, .0013, .0042), (0, .002 + (i % 4) * .0014, z + a * .1), PLASTIC.of("e8e8e2" if i % 5 else "1a1a1b"), (0, k.r.uniform(-3, 3), 0), bevel=0, fine=0 if i % 3 == 0 else 2)
        k.box((.007, .005, .007), (.131, .003 + (i % 4) * .0014, z + a), PLASTIC.of("e8e8e2" if i % 5 else "1a1a1b"), bevel=.001, fine=2)
    k.tube([(-.02, .001, -.032), (-.02, .009, -.028), (-.02, .009, .028), (-.02, .001, .032)], .004, RUBBER.of("b84a30"), 6, flat=.3)


@model("items", "first_aid", 5)
def first_aid(k, n):
    if n == 0:
        k.box((.26, .17, .085), (0, .085, 0), PAINT.of("d8dad6"), bevel=.010)
        k.box((.262, .003, .087), (0, .12, 0), BLACK.shade(.6), bevel=0, fine=2)
        for a, b in ((.070, .022), (.022, .070)):
            k.box((a, b, .002), (0, .070, .0430), PAINT.of("b81c18"), bevel=0)
        k.tube([(-.045, .168, 0), (-.040, .192, 0), (.040, .192, 0), (.045, .168, 0)], .006, BLACK, 8)
        for s in (-1, 1):
            k.box((.022, .026, .006), (s * .085, .120, .045), CHROME, bevel=.002, fine=2)
    elif n == 1:
        k.lathe([(.008, 0), (.026, 0), (.026, .055), (.008, .055)], (0, 0, 0), FABRIC.of("e8e4d8"), sides=24, edges=(1, 2))
        k.sheet(.11, .053, lambda x, z: .0015 + .002 * abs(math.sin(x * 40)), (.075, 0, .0), FABRIC.of("e8e4d8"), nx=8, nz=2)
    elif n == 2:
        k.push((0, .008, 0), (0, 0, -90))
        k.lathe([(0, -.045), (.0075, -.045), (.0078, .030), (.004, .036), (.0025, .042)], (0, 0, 0), GLASS, sides=14)
        k.cyl(.0068, .030, (0, -.015, 0), Mat("plastic", "c87838"), sides=12, bevel=0)
        k.cyl(.0025, .055, (0, -.062, 0), PLASTIC.of("e8e8e4"), sides=8, bevel=0)
        k.cyl(.0085, .002, (0, -.090, 0), PLASTIC.of("e8e8e4"), sides=14, bevel=0)
        k.cyl(.013, .002, (0, -.045, 0), PLASTIC.of("e8e8e4"), sides=14, bevel=0)
        k.cyl(.0005, .035, (0, .058, 0), CHROME, sides=5, bevel=0)
        k.pop()
    elif n == 3:
        k.tube([(math.cos(a) * .045, .019, math.sin(a) * .032) for a in [TAU * i / 20 for i in range(20)]], .019, FABRIC.of("1c1d1f"), 6, close=True, flat=.12)
        rod(k, (-.045, .044, .034), (.045, .044, .034), .0055, BLACK.shade(1.6), 10)
        k.box((.032, .030, .008), (.02, .020, .034), BLACK, bevel=.002, fine=2)
    else:
        k.push((0, .0, 0))
        k.box((.030, .052, .024), (0, .026, 0), PLASTIC.of("3a78c0"), bevel=.006)
        k.box((.027, .022, .040), (0, .013, .024), PLASTIC.of("3a78c0"), bevel=.006)
        k.box((.022, .017, .012), (0, .013, .046), PLASTIC.of("d8dcd8"), bevel=.003)
        k.cyl(.0105, .034, (0, .062, 0), CHROME, sides=16, bevel=.003)
        k.pop()


@model("items", "car_tool", 9)
def car_tool(k, n):
    if n == 0:                                        # key cloner
        k.box((.095, .030, .165), (0, .015, 0), BLACK, bevel=.007)
        k.box((.070, .001, .045), (0, .0305, -.045), glow("60d0ff", .6), bevel=0)
        k.text("COPY 82%", .010, (0, .0315, -.045), BLACK, (-90, 0, 0), font=SANS, depth=0, fine=1)
        for r in range(3):
            for c in range(3):
                k.box((.018, .004, .012), ((c - 1) * .024, .0315, .005 + r * .019), BLACK.shade(2.2) if (r, c) != (2, 2) else PAINT.of("3a9a3a"), bevel=.001, fine=2)
        k.tube([(0, .018, -.08), (.03, .010, -.13), (-.02, .004, -.16), (.04, .004, -.19)], .003, RUBBER, 6)
        k.box((.020, .010, .030), (.052, .006, -.205), PAINT.of("d8901c"), (0, -40, 0), bevel=.002)
    elif n == 1:                                      # relay box
        k.box((.15, .045, .20), (0, .0225, 0), CAST, bevel=.005)
        k.tube([(-.05, .045, -.08), (-.05, .19, -.08)], [.005, .0035], RUBBER, 8)
        k.tube([(.05, .045, -.08), (.05, .19, -.08)], [.005, .0035], RUBBER, 8)
        for i in range(3):
            k.cyl(.003, .003, (-.03 + i * .03, .0465, .05), glow(["50ff60", "ffb030", "ff3020"][i], 1.0), sides=8, bevel=0)
        k.box((.05, .001, .022), (0, .0455, 0), PAINT.of("d8d8d2"), bevel=0, fine=2)
        k.cyl(.008, .008, (.045, .049, .05), BLACK, sides=12, bevel=.002)
    elif n == 2:                                      # code reader
        k.soft((.090, .026, .170), (0, .013, 0), PLASTIC.of("b82a1c"), puff=.05, round_=.4, n=6)
        k.box((.062, .002, .048), (0, .0262, -.035), BLACK, bevel=0)
        k.box((.054, .001, .040), (0, .0275, -.035), glow("a8c070", .45), bevel=0)
        k.text("P0420", .014, (0, .0285, -.035), BLACK, (-90, 0, 0), font=SANS, depth=0, fine=1)
        for i in range(4):
            a = TAU * i / 4
            k.box((.014, .004, .014), (math.cos(a) * .017, .027, .032 + math.sin(a) * .017), BLACK, bevel=.002, fine=2)
        k.tube([(0, .013, -.085), (0, .008, -.13), (.05, .005, -.16), (.09, .005, -.11), (.10, .008, -.04)], .004, RUBBER, 6)
        k.box((.040, .018, .032), (.10, .009, -.020), BLACK, bevel=.003)
    elif n == 3:                                      # tracker with a magnet
        k.box((.075, .024, .050), (0, .012, 0), BLACK, bevel=.005)
        k.cyl(.016, .003, (0, .0255, 0), STEEL, sides=20, bevel=0)
        k.cyl(.002, .001, (.030, .0245, .016), glow("ff3020", 1.5), sides=8, bevel=0)
    elif n == 4:                                      # spike strip
        for i in range(12):
            x = (i - 5.5) * .11
            for s in (-1, 1):
                k.box((.125, .008, .014), (x, .010, 0), CAST, (0, s * 38, 0), bevel=.002, fine=0 if s > 0 else 2)
            for z in (-.035, .035):
                k.cyl(.0045, .045, (x + z * .8, .034, z), CHROME, sides=6, r2=.0005, bevel=0)
    elif n == 5:                                      # jump leads
        for q, c in ((0, "b81c18"), (1, "17181a")):
            m = RUBBER.of(c)
            pts = [(math.cos(i * .62) * (.10 + .012 * math.sin(i)), .008 + i * .0022 + q * .004, math.sin(i * .62) * (.085 + .01 * math.cos(i * 1.3))) for i in range(24)]
            k.tube(pts, .0055, m, 6)
            for e in (0, 1):
                k.push((.15 + e * .05, 0, -.05 + q * .075 + e * .018), (0, 20 + e * 30, 0))
                for s in (-1, 1):
                    k.tube([(0, .014 + s * .003, 0), (.045, .014 + s * .012, 0), (.085, .014 + s * .012, 0)], [.004, .007, .006], m, 6)
                    k.tube([(0, .014 + s * .004, 0), (-.030, .014 + s * .010, 0), (-.050, .014 + s * .002, 0)], [.005, .006, .003], Mat("chrome", "c87a40"), 6)
                k.pop()
    elif n == 6:                                      # tow strap
        for i in range(5):
            k.tube([(math.cos(a) * (.07 + i * .010), .024, math.sin(a) * (.05 + i * .010)) for a in [TAU * j / 22 for j in range(22)]], .024, FABRIC.of("e8a81c"), 5, close=True, flat=.10, fine=0 if i in (0, 4) else 2)
        for s in (-1, 1):
            k.tube([(s * .14, .010, 0), (s * .19, .010, .020), (s * .215, .010, -.005), (s * .19, .010, -.026)], .008, ZINC, 8)
            k.box((.05, .004, .044), (s * .125, .010, 0), FABRIC.of("e8a81c"), bevel=0)
    elif n == 7:                                      # tire iron, a cross
        for a in (0, 90):
            k.push((0, .013, 0), (0, a, 0))
            rod(k, (-.19, 0, 0), (.19, 0, 0), .0085, CHROME, 10)
            for s in (-1, 1):
                k.cyl(.0135, .036, (s * .185, 0, 0), CHROME, (0, 0, 90), sides=12, bevel=.002)
            k.pop()
    else:                                             # scissor jack
        k.box((.09, .008, .10), (0, .004, 0), CAST, bevel=.002)
        k.box((.06, .012, .06), (0, .175, 0), CAST, bevel=.003)
        for s in (-1, 1):
            for y0, y1 in ((.012, .090), (.170, .090)):
                k.push((s * .055, (y0 + y1) / 2, 0), (0, 0, math.degrees(math.atan2(y1 - y0, s * .10))))
                k.box((.13, .014, .044), (0, 0, 0), PAINT.of("b82018"), bevel=.003)
                k.pop()
            k.cyl(.010, .056, (s * .108, .090, 0), STEEL, (90, 0, 0), sides=12, bevel=.002)
        rod(k, (-.15, .090, 0), (.13, .090, 0), .0065, CHROME, 10)


@model("items", "sports", 12)
def sports(k, n):
    if n == 0:                                        # baseball bat
        k.push((0, .033, 0), (0, 0, -90))
        k.lathe([(0, -.42), (.024, -.420), (.026, -.412), (.015, -.400), (.0125, -.30), (.015, -.10), (.026, .12), (.033, .26), (.033, .38), (.026, .412), (0, .418)], (0, 0, 0), ASH, sides=20)
        k.tube([(math.cos(i * .8) * .0137, -.39 + i * .0042, math.sin(i * .8) * .0137) for i in range(46)], .0022, FABRIC.of("1c1c1d"), 4, fine=1)
        k.pop()
        k.text("ORCAS", .022, (.24, .0668, 0), PAINT.of("1c3a6a"), (-90, 0, 0), font=HEAVY, depth=0, fine=2)
    elif n in (1, 11):
        if n == 1:                                    # basketball
            m = RUBBER.of("b8581c")
            k.ball(.12, (0, .12, 0), m, 28)
            for t in ((0, 0, 0), (90, 0, 0), (0, 0, 90)):
                k.push((0, .12, 0), t)
                k.tube([(math.cos(a) * .1202, 0, math.sin(a) * .1202) for a in [TAU * i / 36 for i in range(36)]], .0018, BLACK, 5, close=True)
                k.pop()
            for s in (-1, 1):
                k.tube([(math.cos(a) * .078 * 1.0, .12 + math.sin(a) * .078, s * math.sqrt(max(.1202 ** 2 - .078 ** 2, 0))) for a in [TAU * i / 26 for i in range(26)]], .0018, BLACK, 5, close=True, fine=2)
        else:                                         # dumbbell
            rod(k, (-.09, .058, 0), (.09, .058, 0), .0145, CHROME, 14)
            for s in (-1, 1):
                k.cyl(.058, .062, (s * .100, .058, 0), RUBBER, (0, 0, 90), sides=6, bevel=.008, start=0)
                k.text("25", .040, (s * .1325, .058, 0), PAINT.of("d8d8d4"), (0, s * 90, 0), font=HEAVY, depth=.001, fine=2)
    elif n == 2:                                      # football
        k.push((0, .085, 0), (0, 0, -90))
        k.lathe([(.085 * math.cos(math.radians(a)) ** 1.25, .145 * math.sin(math.radians(a))) for a in range(-90, 91, 12)], (0, 0, 0), LEATHER.of("7a3a1c"), sides=24)
        for s in (-1, 1):
            k.lathe([(.0575, s * .090), (.0520, s * .098)][::s], (0, 0, 0), PAINT.of("e8e4d8"), sides=24, fine=2)
        k.pop()
        k.box((.10, .002, .004), (0, .1712, 0), PAINT.of("e8e4d8"), bevel=0)
        for i in range(7):
            k.box((.004, .003, .024), (-.045 + i * .015, .1712, 0), PAINT.of("e8e4d8"), bevel=0, fine=2)
    elif n == 3:                                      # golf club
        rod(k, (-.52, .012, 0), (.42, .010, 0), .0062, CHROME, 8)
        k.tube([(-.53, .012, 0), (-.30, .012, 0)], [.0125, .0095], RUBBER, 12)
        k.soft((.085, .030, .11), (.45, .017, -.045), Mat("chrome", "4a4c50"), (0, 0, 0), .3, .45, n=8)
    elif n == 4:                                      # skateboard
        o = ring(.105, 10, -90, 90, .295) + ring(.105, 10, 90, 270, -.295)
        flat(k, [(x, y) for x, y in o], .010, .085, WOOD.of("c89858"), .002)
        flat(k, inset_(o, .003), .0012, .095, Mat("concrete", "26262a"), 0)
        for s in (-1, 1):
            k.box((.055, .016, .055), (s * .205, .076, 0), CAST, bevel=.003)
            rod(k, (s * .205, .030, -.095), (s * .205, .030, .095), .007, STEEL, 8)
            k.box((.030, .040, .050), (s * .205, .052, 0), STEEL, bevel=.005)
            for z in (-1, 1):
                k.cyl(.028, .034, (s * .205, .028, z * .082), PLASTIC.of("e85a8a"), (90, 0, 0), sides=18, bevel=.006)
                k.cyl(.011, .036, (s * .205, .028, z * .082), STEEL, (90, 0, 0), sides=10, bevel=0, fine=2)
        flat(k, star_(5, .06, .025), .0008, .0842, PAINT.of("d03a28"), 0, 2)
    elif n == 5:                                      # surfboard
        k.loft([[(x, .06 + rise + math.sin(a) * t, math.cos(a) * w) for a in [TAU * i / 14 for i in range(14)]] for x, w, t, rise in ((-.90, .06, .008, .02), (-.84, .13, .018, .012), (-.60, .21, .028, .002), (-.10, .255, .033, 0), (.40, .235, .031, .006), (.70, .16, .024, .040), (.88, .06, .012, .085), (.93, .010, .004, .105))], PAINT.of("e8e4d4"))
        k.box((1.62, .0015, .008), (-.05, .0935, 0), WOOD.of("6a4022"), bevel=0, fine=2)
        k.box((.11, .0015, .47), (.18, .0935, 0), PAINT.of("2a7a8a"), bevel=0, fine=2)
        k.cut([(0, 0), (.10, 0), (.055, -.055), (.0, -.060)], .008, (-.80, .046, 0), PLASTIC.of("2a7a8a"), bevel=.002)
    elif n == 6:                                      # kayak paddle
        rod(k, (-.72, .018, 0), (.72, .018, 0), .0145, Mat("chrome", "3a3c40"), 12)
        for s in (-1, 1):
            k.loft([[(s * x, .018 + math.sin(a) * t, math.cos(a) * w + z) for a in [TAU * i / 10 for i in range(10)]][::s] for x, w, t, z in ((.70, .018, .016, 0), (.78, .060, .009, .004), (.92, .085, .005, .008), (1.04, .072, .005, .010), (1.10, .030, .004, .012))], PLASTIC.of("e8781c"))
            k.cyl(.024, .008, (s * .62, .018, 0), RUBBER, (0, 0, 90), sides=14, bevel=.002, fine=2)
    elif n == 7:                                      # fishing rod
        k.tube([(-.75, .026, 0), (.2, .024, 0), (.95, .012, 0)], [.0065, .0042, .0014], Mat("chrome", "2a4a5a"), 8)
        k.tube([(-.92, .026, 0), (-.70, .026, 0)], .0135, Mat("cardboard", "b8864a"), 12)
        k.cyl(.0105, .10, (-.62, .026, 0), BLACK, (0, 0, 90), sides=12)
        k.cyl(.024, .034, (-.60, .026, .055), Mat("chrome", "b8bac0"), (0, 0, 90), sides=18, bevel=.004)
        k.box((.05, .012, .030), (-.62, .026, .025), CAST, bevel=.003)
        k.tube([(-.62, .026, .055), (-.62, .055, .060), (-.62, .062, .080)], .003, CHROME, 6)
        for i in range(6):
            x = -.45 + i * .25
            k.tube([(x, .0245 + math.cos(a) * (.011 - i * .001), .010 + math.sin(a) * (.011 - i * .001)) for a in [TAU * j / 10 for j in range(10)]], .0008, CHROME, 4, close=True, fine=1)
        k.tube([(-.58, .030, .05), (-.45, .0245, .012), (.95, .012, .004)], .0004, PAPER, 3, fine=1)
    elif n == 8:                                      # tackle box
        k.box((.36, .15, .19), (0, .075, 0), PLASTIC.of("2f6a4a"), bevel=.008)
        k.box((.365, .045, .195), (0, .172, 0), PLASTIC.of("2f6a4a").shade(.8), bevel=.008)
        k.tube([(-.07, .192, 0), (-.06, .225, 0), (.06, .225, 0), (.07, .192, 0)], .0085, BLACK, 8)
        for s in (-1, 1):
            k.box((.036, .040, .008), (s * .12, .150, .098), BRASS, bevel=.002)
        k.text("DUTCH'S", .036, (0, .075, .0955), PAINT.of("e8d8a0"), font=HEAVY, depth=.0006, fine=2)
    elif n == 9:                                      # puck
        k.cyl(.038, .025, (0, .0125, 0), RUBBER, sides=30, bevel=.002)
        k.cyl(.026, .0006, (0, .0253, 0), PAINT.of("1c5a7a"), sides=24, bevel=0, fine=2)
    else:                                             # hockey stick
        k.box((1.18, .020, .030), (-.12, .015, 0), Mat("chrome", "26282c"), bevel=.004)
        k.push((.462, .015, .0), (0, -44, 0))
        k.box((.28, .010, .062), (.10, 0, .0), PLASTIC.of("26282c"), bevel=.003)
        k.pop()
        for i in range(12):
            k.box((.010, .0212, .0312), (-.68 + i * .014, .015, 0), FABRIC.of("e8e8e4"), bevel=.001, fine=2 if i % 2 else 0)
        k.text("BREAKER", .022, (.05, .0254, 0), PAINT.of("d03a28"), (-90, 0, 0), font=HEAVY, depth=0, fine=2)


def star_(n, a, b):
    return [(math.cos(math.radians(90 + i * 180 / n)) * (a if i % 2 == 0 else b), math.sin(math.radians(90 + i * 180 / n)) * (a if i % 2 == 0 else b)) for i in range(n * 2)]


def inset_(o, by):
    from .signs import inset
    return inset(o, by)


@model("items", "toy", 6)
def toy(k, n):
    if n == 0:                                        # bear
        f, l = Mat("carpet", "9a6a3a"), Mat("carpet", "d8b888")
        k.soft((.13, .15, .11), (0, .085, 0), f, puff=.4, round_=.5, rough=.002, n=9)
        k.ball(.058, (0, .200, .004), f, 16)
        k.ball(.027, (0, .188, .052), l, 12)
        k.ball(.0085, (0, .197, .077), BLACK, 8)
        for s in (-1, 1):
            k.ball(.021, (s * .044, .248, 0), f, 12, squash=(1, 1, .6))
            k.ball(.012, (s * .044, .248, .010), l, 8, squash=(1, 1, .5), fine=2)
            k.ball(.0055, (s * .021, .212, .055), Mat("chrome", "1a1512"), 8)
            k.soft((.044, .105, .046), (s * .078, .110, .022), f, (-30, 0, s * 28), .4, .5, n=5)
            k.soft((.054, .052, .110), (s * .048, .028, .066), f, (0, s * 14, 0), .4, .5, n=5)
            k.cyl(.019, .003, (s * .062, .029, .121), l, (90, 0, 0), sides=12, bevel=0, fine=2)
        for s in (-1, 1):
            k.cut([(0, 0), (s * .030, .014), (s * .030, -.014)][::s], .006, (0, .148, .054), PAINT.of("b82a28"), bevel=.001)
    elif n == 1:                                      # tin robot
        t = Mat("paint", "3a8a8a")
        k.box((.075, .085, .055), (0, .100, 0), t, bevel=.004)
        k.box((.052, .046, .046), (0, .170, 0), t, bevel=.004)
        for s in (-1, 1):
            k.box((.027, .058, .036), (s * .021, .033, 0), CHROME, bevel=.003)
            k.box((.034, .014, .056), (s * .021, .007, .006), PAINT.of("b82a28"), bevel=.003)
            k.tube([(s * .038, .130, 0), (s * .056, .122, 0), (s * .056, .080, .014)], .0085, CHROME, 8)
            k.tube([(s * .056, .078, .014), (s * .050, .066, .020)], .009, PAINT.of("b82a28"), 6)
            k.cyl(.0085, .004, (s * .012, .176, .0245), glow("ffd040", .8), (90, 0, 0), sides=12, bevel=0)
            k.cyl(.006, .006, (s * .029, .170, 0), CHROME, (0, 0, 90), sides=10, bevel=.001)
        k.box((.028, .005, .002), (0, .156, .0235), BLACK, bevel=0)
        for i in range(3):
            k.cyl(.006, .003, (-.018 + i * .018, .118, .0285), PAINT.of(["d8a820", "b82a28", "3a9a3a"][i]), (90, 0, 0), sides=12, bevel=0)
        k.box((.045, .018, .002), (0, .088, .0285), PAINT.of("e8e4d8"), bevel=0, fine=2)
        rod(k, (0, .192, 0), (0, .215, 0), .0015, CHROME, 6)
        k.ball(.0045, (0, .217, 0), PAINT.of("b82a28"), 8)
        k.cyl(.003, .02, (0, .10, -.035), CHROME, (90, 0, 0), sides=6, fine=2)
        k.box((.022, .012, .003), (0, .10, -.046), CHROME, bevel=.001, fine=2)
    elif n == 2:                                      # race car
        p = PAINT.of("c8281c")
        k.loft([[(x, y0, -w), (x, y0, w), (x, y1, w * .8), (x, y1, -w * .8)] for x, y0, y1, w in ((-.070, .012, .034, .022), (-.030, .008, .038, .028), (.010, .008, .030, .024), (.060, .008, .020, .014), (.082, .010, .015, .010))], p)
        k.ball(.012, (-.012, .040, 0), PAINT.of("e8e4d8"), 12)
        k.box((.016, .003, .062), (-.072, .044, 0), p, bevel=.001)
        k.box((.020, .003, .070), (.078, .010, 0), p, bevel=.001)
        for x, q in ((-.050, .0175), (.050, .0150)):
            for s in (-1, 1):
                k.cyl(q, .018, (x, q, s * .036), RUBBER, (90, 0, 0), sides=18, bevel=.003)
                k.cyl(q * .5, .019, (x, q, s * .036), CHROME, (90, 0, 0), sides=12, bevel=0, fine=2)
        k.cyl(.011, .001, (.036, .0265, 0), PAINT.of("e8e4d8"), (0, 0, -12), sides=16, bevel=0, fine=2)
        k.text("7", .015, (.036, .0278, 0), BLACK, (-90, 0, 0), font=HEAVY, depth=0, fine=1)
    elif n == 3:                                      # blocks
        for i, (x, y, z, t, ch, c) in enumerate(((-.025, .02, 0, 8, "R", "b82a28"), (.024, .02, .006, -14, "A", "2456a8"), (.002, .06, .002, 24, "I", "d8a020"), (.075, .02, .02, 40, "N", "3a8a3a"))):
            k.push((x, y, z), (0, t, 0))
            k.box((.038, .038, .038), (0, 0, 0), WOOD.of("d8b888"), bevel=.003)
            for q in range(4):
                k.push((0, 0, 0), (0, q * 90, 0))
                k.box((.030, .030, .0008), (0, 0, .0192), PAINT.of(c), bevel=0, fine=2)
                k.text(ch, .022, (0, 0, .0199), PAINT.of("f0e8d8"), font=HEAVY, depth=0, fine=2)
                k.pop()
            k.text(ch, .026, (0, .0194, 0), PAINT.of(c), (-90, 0, 0), font=HEAVY, depth=0, fine=2)
            k.pop()
    elif n == 4:                                      # orca
        b, wh = PLASTIC.of("16181c"), PLASTIC.of("e8e8e4")
        k.loft([[(x, y + math.sin(a) * h, math.cos(a) * w) for a in [TAU * i / 14 for i in range(14)]] for x, y, w, h in ((-.115, .040, .004, .005), (-.085, .038, .012, .014), (-.040, .036, .026, .029), (.010, .035, .033, .034), (.055, .034, .029, .030), (.085, .032, .018, .020), (.100, .030, .005, .006))], b)
        k.soft((.13, .020, .040), (.025, .010, 0), wh, puff=.4, round_=.5, n=6)
        k.cut([(-.016, 0), (.022, 0), (-.008, .048), (-.016, .046)], .006, (-.005, .066, 0), b, bevel=.002)
        flat(k, [(-.112, 0), (-.150, .040), (-.140, .008), (-.140, -.008), (-.150, -.040)], .005, .038, b, .001)
        for s in (-1, 1):
            k.ball(.008, (.070, .046, s * .0215), wh, 10, squash=(1.5, .7, .5))
            k.ball(.0022, (.080, .038, s * .0190), CHROME, 6, fine=2)
            k.push((.035, .020, s * .030), (s * 30, 0, 0))
            k.soft((.034, .006, .036), (0, 0, s * .014), b, puff=.3, round_=.5, n=4)
            k.pop()
    else:                                             # duck
        y = PLASTIC.of("f0c41c")
        k.soft((.075, .052, .058), (0, .027, 0), y, puff=.5, round_=.5, n=8)
        k.ball(.023, (.020, .068, 0), y, 16)
        k.tube([(-.028, .040, 0), (-.044, .052, 0), (-.050, .062, 0)], [.014, .009, .002], y, 8)
        k.soft((.020, .007, .020), (.044, .064, 0), PLASTIC.of("e8701c"), puff=.3, round_=.5, n=4)
        for s in (-1, 1):
            k.ball(.0038, (.036, .075, s * .0125), BLACK, 8)
            k.soft((.040, .022, .008), (-.004, .034, s * .029), y.shade(.93), puff=.4, round_=.5, n=4)


@model("items", "trophy", 2)
def trophy(k, n):
    k.box((.085, .035, .085), (0, .0175, 0), Mat("stone", "2a2a2c"), bevel=.003)
    k.box((.060, .018, .001), (0, .018, .043), BRASS, bevel=0)
    k.text(["300 CLUB", "BIGGEST COHO"][n], .0075, (0, .018, .0438), BLACK, font=HEAVY, depth=0, fine=1)
    if n == 0:
        k.lathe([(.024, .035), (.010, .045), (.007, .075), (.010, .100), (.030, .125), (.040, .170), (.043, .205), (.040, .205), (.036, .165), (0, .130)], (0, 0, 0), BRASS, sides=26)
        for s in (-1, 1):
            k.tube([(s * .040, .185, 0), (s * .064, .190, 0), (s * .062, .155, 0), (s * .032, .135, 0)], .004, BRASS, 8)
    else:
        from .signs import fish
        rod(k, (0, .035, 0), (0, .10, 0), .006, BRASS, 10)
        k.cut(fish(0, 0, .16), .018, (0, .135, 0), BRASS, (0, 0, 24), bevel=.007)


@model("items", "candle", 3)
def candle(k, n):
    wax = Mat("ceramic", ["e8dcc0", "e8e4d8", "e8d8c0"][n])
    if n == 0:
        k.lathe([(0, 0), (.034, 0), (.037, .004), (.037, .080), (.035, .080), (.035, .006)], (0, 0, 0), GLASS, sides=24)
        k.cyl(.0345, .052, (0, .030, 0), wax, sides=22, bevel=.002)
        k.box((.040, .028, .001), (0, .036, .0372), PAPER, bevel=0, fine=2)
        k.text("WET CEDAR", .006, (0, .037, .0382), BLACK, font=SANS, depth=0, fine=1)
        top = .056
    elif n == 1:
        k.lathe([(0, 0), (.036, 0), (.038, .006), (.010, .012), (.009, .030), (.014, .040), (.012, .040)], (0, 0, 0), BRASS, sides=22)
        k.cyl(.0095, .20, (0, .135, 0), wax, sides=14, bevel=.002)
        k.tube([(.0095, .20, 0), (.0100, .17, .001), (.0098, .155, 0)], [.002, .003, .0025], wax, 6, fine=2)
        top = .235
    else:
        k.lathe([(0, 0), (.024, 0), (.027, .010), (.030, .055), (.028, .055), (.026, .012)], (0, 0, 0), Mat("chrome", "a82a30", glass=True), sides=20)
        k.cyl(.0245, .030, (0, .020, 0), wax, sides=18, bevel=.002)
        top = .036
    rod(k, (0, top, 0), (0, top + .010, 0), .0008, BLACK, 5)
    k.lathe([(0, 0), (.0038, .005), (.0030, .012), (0, .026)], (0, top + .006, 0), glow("ffb040", 2.4), sides=8)


@model("items", "musical", 4)
def musical(k, n):
    if n < 2:                                         # guitar, ukulele, on their back
        s = 1.0 if n == 0 else .56
        wood = WOOD.of("b06a2c" if n == 0 else "7a4422")
        k.push((0, 0, 0), (0, 0, 0), s)
        o = []
        for i in range(48):
            a = TAU * i / 48
            x = math.cos(a) * .245
            w = (.185 if x < 0 else .140) * abs(math.sin(a)) ** .72
            w -= .034 * math.exp(-((x - .045) / .065) ** 2) * (1 if abs(math.sin(a)) > .3 else 0)
            o.append((x - .22, math.copysign(w, math.sin(a))))
        flat(k, o, .090, .002, wood.shade(.6), .004)
        flat(k, inset_(o, .003), .003, .091, wood, .001)
        flat(k, ring(.048, 24, x=-.13), .0008, .0942, BLACK.shade(.3), 0)
        flat(k, ring(.054, 24, x=-.13), .0004, .0940, PAPER, 0, 2)
        k.box((.030, .010, .13), (-.32, .098, 0), WOOD.of("3a2214"), bevel=.003)
        k.box((.48, .020, .048), (.10, .092, 0), WOOD.of("6a3a1c"), bevel=.006)
        k.box((.46, .006, .046), (.09, .104, 0), WOOD.of("2a1a10"), bevel=.001)
        for i in range(14):
            k.box((.0018, .002, .046), (.31 - .021 * i * (1 - i * .012), .1078, 0), CHROME, bevel=0, fine=1)
        k.push((.385, .094, 0), (0, 0, -10))
        k.box((.14, .016, .066), (0, 0, 0), WOOD.of("6a3a1c"), bevel=.004)
        many = 3 if n == 0 else 2
        for q in range(many):
            for z in (-1, 1):
                k.cyl(.0035, .018, (-.040 + q * .036, .012, z * .022), CHROME, sides=8, bevel=0, fine=2)
                k.soft((.016, .009, .014), (-.040 + q * .036, -.002, z * .046), CHROME, puff=.3, round_=.45, n=4, fine=2)
        k.pop()
        strings = 6 if n == 0 else 4
        for i in range(strings):
            z = (i - (strings - 1) / 2) * (.0085 if n == 0 else .011)
            k.tube([(-.32, .106, z * 1.15), (.325, .1105, z * .9), (.40, .098, z)], .0006, CHROME, 4, fine=1)
        k.pop()
    elif n == 2:                                      # harmonica
        k.box((.100, .014, .024), (0, .013, 0), WOOD.of("5a3018"), bevel=.001)
        for s in (-1, 1):
            k.box((.104, .005, .026), (0, .013 + s * .0085, 0), CHROME, bevel=.002)
        for i in range(10):
            k.box((.0060, .0085, .001), (-.041 + i * .0091, .013, .0122), BLACK.shade(.3), bevel=0, fine=2)
        k.text("BLUE HERON", .008, (0, .0246, 0), PAINT.of("1c3a6a"), (-90, 0, 0), font=HEAVY, depth=0, fine=1)
    else:                                             # trumpet
        y = .055
        k.push((0, y, 0), (0, 0, -90))
        k.lathe([(.0060, -.02), (.0070, .10), (.0105, .155), (.0200, .185), (.040, .208), (.060, .216), (.0605, .2175), (.040, .211), (.018, .190), (.008, .158)], (0, 0, 0), BRASS, sides=28)
        k.lathe([(.0095, -.265), (.0135, -.262), (.0120, -.250), (.0050, -.236), (.0050, -.20)], (0, 0, 0), CHROME, sides=16)
        k.pop()
        k.tube([(-.20, y, 0), (.10, y, .0), (.125, y - .008, 0), (.130, y - .025, 0), (.120, y - .040, 0), (.09, y - .046, 0), (-.05, y - .046, 0)], .0058, BRASS, 10)
        k.tube([(-.02, y, .0), (-.10, y, .0), (-.122, y - .012, .0), (-.122, y - .036, 0), (-.10, y - .046, 0), (.02, y - .046, 0)], .0058, BRASS, 10)
        for i in range(3):
            x = -.022 + i * .022
            k.cyl(.0096, .085, (x, y - .020, 0), BRASS, sides=14, bevel=.002)
            k.cyl(.0032, .020, (x, y + .032, 0), CHROME, sides=8, bevel=0)
            k.cyl(.0075, .003, (x, y + .043, 0), CHROME, sides=12, bevel=.001)


@model("items", "mask_item", 5)
def mask_item(k, n):
    if n == 0:                                        # ski mask, flat on the table
        k.sheet(.20, .27, lambda x, z: .010 + .009 * math.cos(x * 1.4) * math.cos(z * 1.45) + .002 * math.sin(x * 7 + z * 5), (0, 0, 0), Mat("knit", "1c1e22"), nx=16, nz=18)
        for s in (-1, 1):
            flat(k, [(x + s * .042, y + .035) for x, y in ring(.021, 14)], .0014, .0218, FABRIC.of("a82a28"), 0)
            flat(k, [(x + s * .042, y * .8 + .035) for x, y in ring(.015, 14)], .0014, .0226, BLACK.shade(.2), 0)
        flat(k, [(x * 1.7, y * .7 - .055) for x, y in ring(.017, 14)], .0014, .0205, FABRIC.of("a82a28"), 0)
        flat(k, [(x * 1.7, y * .6 - .055) for x, y in ring(.012, 14)], .0014, .0215, BLACK.shade(.2), 0)
    elif n in (1, 2):
        c = PLASTIC.of("2c2a2a" if n == 1 else "e8e8e4")
        k.push((0, .0, 0))
        k.soft((.19, .25, .16), (0, .125, -.02), c, puff=.4, round_=.5, n=9)
        if n == 1:
            f = PLASTIC.of("5a4a42")
            k.soft((.125, .060, .05), (0, .165, .055), f, puff=.4, round_=.5, n=6)
            k.soft((.105, .085, .075), (0, .080, .060), f, puff=.4, round_=.5, n=7)
            for s in (-1, 1):
                k.ball(.0135, (s * .032, .152, .078), BLACK.shade(.2), 10)
                k.ball(.009, (s * .016, .112, .096), BLACK.shade(.2), 8)
                k.ball(.026, (s * .096, .140, -.02), f, 10, squash=(.5, 1, .8))
            k.box((.070, .006, .012), (0, .066, .094), BLACK.shade(.2), bevel=0)
        else:
            k.loft([[(math.cos(a) * w, y + math.sin(a) * h, z) for a in [TAU * i / 12 for i in range(12)]] for z, y, w, h in ((.040, .120, .040, .034), (.085, .114, .026, .024), (.135, .104, .015, .016), (.160, .092, .003, .005))], PLASTIC.of("e8a01c"))
            for s in (-1, 1):
                k.ball(.015, (s * .046, .160, .042), BLACK.shade(.2), 12)
                k.ball(.0045, (s * .049, .166, .055), PAINT.of("e8e8e4"), 6, fine=2)
        k.pop()
    elif n == 3:                                      # welding mask
        k.loft([[(math.cos(math.radians(a)) * r, y, math.sin(math.radians(a)) * r * .9) for a in range(-12, 193, 17)] for y, r in ((0, .062), (.05, .098), (.16, .118), (.25, .105), (.29, .070))], CAST, close=False, caps=False)
        k.box((.125, .072, .016), (0, .185, .108), BLACK, bevel=.003)
        k.box((.100, .048, .002), (0, .185, .1172), Mat("chrome", "1c3a24"), bevel=0)
        for s in (-1, 1):
            k.cyl(.018, .014, (s * .120, .19, 0), BLACK.shade(1.5), (0, 0, 90), sides=8, bevel=.003)
        k.tube([(-.112, .19, 0), (-.09, .20, -.08), (0, .205, -.115), (.09, .20, -.08), (.112, .19, 0)], .012, PLASTIC.of("3a3c40"), 6, flat=.2)
    else:                                             # gas mask
        m = RUBBER.of("26282a")
        k.soft((.165, .22, .13), (0, .115, 0), m, puff=.4, round_=.5, n=9)
        for s in (-1, 1):
            k.push((s * .040, .148, .056), (-6, s * 16, 0))
            k.lathe([(.031, 0), (.034, .006), (.031, .012), (.028, .010)], (0, 0, 0), STEEL, (90, 0, 0), 22)
            k.cyl(.029, .002, (0, 0, .008), Mat("chrome", "4a5a58"), (90, 0, 0), sides=20, bevel=0)
            k.pop()
            k.push((s * .066, .066, .048), (12, s * 52, 0))
            k.cyl(.034, .034, (0, 0, .014), PLASTIC.of("5a5f4a"), (90, 0, 0), sides=22, bevel=.004)
            for i in range(4):
                k.cyl(.027 - i * .006, .001, (0, 0, .0316 + i * .0003), PLASTIC.of("3a3e30" if i % 2 else "5a5f4a"), (90, 0, 0), sides=18, bevel=0, fine=2)
            k.pop()
        k.cyl(.021, .026, (0, .064, .070), BLACK, (74, 0, 0), sides=18, bevel=.004)
        for s in (-1, 1):
            k.tube([(s * .070, .17, .02), (s * .085, .19, -.05), (s * .03, .20, -.09)], .008, m.shade(1.4), 6, flat=.25)


@model("items", "case", 7)
def case(k, n):
    """Pistol, rifle, violin, tool, camera, film can, money."""
    if n == 5:
        k.cyl(.135, .024, (0, .012, 0), STEEL, sides=32, bevel=.004)
        k.cyl(.137, .010, (0, .021, 0), STEEL, sides=32, bevel=.003)
        k.box((.12, .001, .040), (0, .0265, .04), PAPER, bevel=0)
        k.text("REEL 3  FERRY", .012, (0, .0275, .04), BLACK, (-90, 0, 0), font=F + "segoeprb.ttf", depth=0, fine=1)
        return
    if n == 2:
        o = []
        for i in range(40):
            a = TAU * i / 40
            x = math.cos(a) * .39
            o.append((x, math.copysign((.125 if x < -.05 else .125 - (x + .05) * .20) * abs(math.sin(a)) ** .35, math.sin(a))))
        flat(k, o, .058, .0, LEATHER.of("2a1a14"), .010)
        flat(k, o, .042, .061, LEATHER.of("2a1a14"), .010)
        k.tube([(-.05, .058, .125), (-.045, .058, .155), (.045, .058, .155), (.05, .058, .125)], .007, LEATHER.of("4a2a1c"), 8)
        for x in (-.16, .16):
            k.box((.026, .032, .006), (x, .060, .118), BRASS, bevel=.001)
        return
    w, h, d, c = {0: (.30, .075, .21, "17181a"), 1: (1.10, .115, .32, "17181a"), 3: (.48, .20, .22, "b8281c"), 4: (.38, .16, .28, "8f9296"), 6: (.44, .125, .32, "a8aaad")}[n]
    m = {3: PAINT.of(c), 4: Mat("steel", c), 6: Mat("steel", c)}.get(n, PLASTIC.of(c))
    k.box((w, h * .52, d), (0, h * .26, 0), m, bevel=.008)
    k.box((w, h * .46, d), (0, h * .755, 0), m, bevel=.008)
    if n in (0, 1):
        many = 5 if n == 0 else 13
        for i in range(many):
            k.box((.016, h * .985 + .006, d * .82), (-w / 2 + w * (i + 1) / (many + 1), h * .49, 0), m.shade(1.2), bevel=.003, fine=2)
    if n in (4, 6):
        for x in (-1, 1):
            for y in (0, 1):
                for z in (-1, 1):
                    k.ball(.014, (x * (w / 2 - .005), .006 + y * (h - .012), z * (d / 2 - .005)), CHROME, 8, fine=2)
        for y in (h * .505,):
            k.box((w + .004, .010, d + .004), (0, y, 0), CHROME, bevel=.002)
    k.tube([(-.055, h * .5, d / 2), (-.050, h * .5, d / 2 + .032), (.050, h * .5, d / 2 + .032), (.055, h * .5, d / 2)], .0085, BLACK if n != 3 else CHROME, 8)
    for s in (-1, 1):
        k.box((.030, h * .36, .010), (s * w * .30, h * .5, d / 2 + .003), CHROME if n > 2 else BLACK.shade(1.7), bevel=.002)
    if n == 3:
        k.text("TORVALD", .050, (0, h + .0005, 0), PAINT.of("f0ece0"), (-90, 0, 0), font=HEAVY, depth=.001, fine=2)
    if n == 1:
        for x in (-.4, .4):
            k.cyl(.006, .012, (x, h * .5, d / 2 + .006), BRASS, (90, 0, 0), sides=8, fine=2)


@model("items", "kitchenware", 9)
def kitchenware(k, n):
    """Frying pan, saucepan, wok, kettle, toaster, blender, drip coffee maker, press, knife block."""
    if n in (0, 1, 2):
        r, h = ((.13, .042), (.095, .095), (.165, .085))[n]
        m = CAST if n != 1 else CHROME
        p = [(0, 0), (r * .78, 0), (r, h), (r + .004, h), (r + .001, h - .003), (r * .77, .004), (0, .004)] if n != 2 else [(0, 0), (.05, .004), (.11, .030), (r, h), (r + .003, h), (.110, .034), (.05, .008), (0, .005)]
        if n == 1:
            p = [(0, 0), (r - .006, 0), (r, .006), (r, h), (r + .004, h + .001), (r - .003, h), (r - .003, .006), (0, .004)]
        k.lathe(p, (0, 0, 0), m, sides=30)
        k.tube([(r, h - .008, 0), (r + .05, h + .006, 0), (r + .19, h + .016, 0)], [.007, .009, .0105], WOOD.of("4a2a18") if n == 2 else BLACK if n == 1 else CAST, 10, flat=.7)
        if n == 1:
            k.cyl(.091, .010, (0, h * .72, 0), Mat("ceramic", "b84a20"), sides=26, bevel=0)
    elif n == 3:
        e = Mat("ceramic", "2a7a8a")
        k.lathe([(0, 0), (.085, 0), (.095, .012), (.092, .060), (.070, .105), (.045, .118), (.044, .122), (0, .130)], (0, 0, 0), e, sides=28)
        k.ball(.012, (0, .138, 0), BLACK, 12)
        k.tube([(.080, .060, 0), (.115, .085, 0), (.135, .112, 0)], [.018, .012, .009], e, 10)
        k.tube([(-.055, .108, 0), (-.060, .170, 0), (0, .205, 0), (.060, .170, 0), (.055, .108, 0)], .006, CHROME, 8)
        k.tube([(-.030, .197, 0), (0, .205, 0), (.030, .197, 0)], .011, BLACK, 10)
    elif n == 4:
        k.soft((.27, .18, .16), (0, .102, 0), CHROME, puff=.08, round_=.30, n=8)
        k.box((.26, .014, .15), (0, .008, 0), BLACK, bevel=.004)
        for z in (-.030, .030):
            k.box((.19, .004, .026), (0, .1925, z), BLACK.shade(.2), bevel=0)
            k.box((.12, .030, .013), (-.01, .200, z), Mat("crust", "c88a4a"), bevel=.004, fine=2)
        k.box((.022, .012, .040), (.146, .130, 0), BLACK, bevel=.003)
        k.cyl(.012, .012, (.142, .060, 0), BLACK, (0, 0, 90), sides=14, bevel=.002)
    elif n == 5:
        k.lathe([(0, 0), (.085, 0), (.088, .010), (.070, .095), (.055, .115), (0, .115)], (0, 0, 0), PLASTIC.of("a82a24"), sides=24)
        k.cyl(.017, .012, (0, .045, .080), CHROME, (78, 0, 0), sides=16, bevel=.002)
        k.lathe([(.048, .115), (.052, .130), (.070, .310), (.066, .310), (.048, .132), (0, .128)], (0, 0, 0), GLASS, sides=20)
        k.lathe([(0, .335), (.028, .335), (.030, .325), (.070, .322), (.072, .308), (0, .308)], (0, 0, 0), BLACK, sides=22)
        k.tube([(.064, .285, 0), (.105, .275, 0), (.100, .190, 0), (.056, .165, 0)], .008, GLASS, 8)
        for i in range(4):
            k.box((.030, .002, .008), (math.cos(TAU * i / 4) * .015, .137 + (i % 2) * .006, math.sin(TAU * i / 4) * .015), CHROME, (0, -90 * i, 18), bevel=0, fine=2)
    elif n == 6:
        k.box((.20, .030, .25), (0, .015, 0), BLACK, bevel=.006)
        k.box((.20, .33, .085), (0, .165, -.080), BLACK, bevel=.008)
        k.box((.20, .085, .24), (0, .30, 0), BLACK, bevel=.010)
        k.cyl(.070, .003, (0, .0315, .035), CHROME, sides=24, bevel=0)
        k.lathe([(0, .034), (.058, .034), (.072, .070), (.066, .125), (.048, .150), (.052, .158), (.049, .158)], (0, 0, .035), GLASS, sides=22)
        k.lathe([(0, .036), (.056, .036), (.0695, .070), (.066, .100), (0, .100)], (0, 0, .035), Mat("chrome", "24130a"), sides=20)
        k.tube([(.050, .150, .06), (.075, .140, .11), (.070, .080, .115), (.055, .070, .075)], .007, BLACK, 8)
        k.box((.060, .024, .002), (0, .305, .1215), glow("50e0b0", .5), bevel=0)
        k.text("6:42", .016, (0, .305, .1230), BLACK, font=SANS, depth=0, fine=1)
    elif n == 7:
        k.lathe([(0, .012), (.046, .012), (.047, .180), (.045, .180), (.045, .016)], (0, 0, 0), GLASS, sides=22)
        k.cyl(.0445, .085, (0, .058, 0), Mat("chrome", "24130a"), sides=20, bevel=0)
        for y in (.018, .170):
            k.lathe([(.0475, y - .005), (.0490, y), (.0475, y + .005)], (0, 0, 0), CHROME, sides=22)
        for i in range(4):
            a = TAU * (i + .5) / 4
            k.tube([(math.cos(a) * .052, 0, math.sin(a) * .052), (math.cos(a) * .049, .02, math.sin(a) * .049), (math.cos(a) * .049, .172, math.sin(a) * .049)], .003, CHROME, 6)
        k.lathe([(.050, .180), (.050, .188), (.020, .200), (0, .202)], (0, 0, 0), CHROME, sides=22)
        rod(k, (0, .200, 0), (0, .245, 0), .003, CHROME, 8)
        k.ball(.011, (0, .250, 0), BLACK, 12)
        k.tube([(.049, .165, 0), (.088, .155, 0), (.088, .050, 0), (.050, .035, 0)], .008, BLACK, 8)
    else:
        k.push((0, 0, 0), (0, 0, 0))
        k.cut([(-.085, 0), (.070, 0), (.070, .06), (-.020, .215), (-.085, .175)], .105, (0, 0, 0), WOOD.of("8a5a30"), (0, 90, 0), bevel=.005)
        for r in range(2):
            for c in range(3):
                k.push((-.032 + c * .032, .178 - r * .068, -.012 + 0 + r * .040 - .0), (60 - 0, 0, 0))
                k.box((.017, .098, .024), (0, .050, 0), BLACK, bevel=.004)
                for q in (-.025, .025):
                    k.cyl(.003, .0182, (0, .050 + q, 0), CHROME, (0, 0, 90), sides=8, bevel=0, fine=2)
                k.pop()
        k.pop()
