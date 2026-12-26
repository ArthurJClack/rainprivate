"""The doors of data/doors.json: the hinge at 0, the rest of it along +x, 1.14 x 2.1, the street (or the room it opens from) at +z.
Drawn by src/view/gates.gd. `a` is the color of the row."""
import math

from kit import A, CAST, CHROME, FABRIC, GLASS, PAINT, PAPER, PLASTIC, RAW, RUBBER, STEEL, WOOD, Mat, glow
from .rough import RUST, WHITE
from .shops import BLACK, f_
from .tools import BRASS, HEAVY, SANS, TAU, rod

W, H = 1.12, 2.085
X = .57                                               # its middle
OAK = WOOD.of("8a5a30")
IRON = CAST.of("26282a")
SIDES = ((1, 0), (-1, 180))


def face(k, s, x=0.0, y=0.0, z=0.0):
    """From here: x to the right for who looks at side s, z out of the door."""
    k.push((x, y, s * z), (0, 0 if s > 0 else 180, 0))


def leaf(k, m, bands, thick=.042, y0=.01, raised=True, deep=.020, x0=.01, x1=1.13):
    """Joinery. bands from the bottom up: (y from, y to, [(x from, x to, what)]), in between it is solid. what: panel, glass, frost, or a color."""
    y = y0
    for a, b, holes in bands:
        k.box((x1 - x0, a - y, thick), ((x0 + x1) / 2, (a + y) / 2, 0), m, bevel=.0025)
        x = x0
        for h0, h1, what in holes:
            k.box((h0 - x, b - a, thick), ((h0 + x) / 2, (a + b) / 2, 0), m, bevel=.0025)
            mid, w, h = ((h0 + h1) / 2, (a + b) / 2, 0), h1 - h0, b - a
            for s in (-1, 1):                         # the molding round it
                z = s * (thick / 2 - .004)
                for e in (-1, 1):
                    k.box((w, .014, .012), (mid[0], mid[1] + e * (h / 2 - .007), z), m.shade(.93), (e * s * 24, 0, 0), bevel=.002, fine=2)
                    k.box((.014, h, .012), (mid[0] + e * (w / 2 - .007), mid[1], z), m.shade(.93), (0, -e * s * 24, 0), bevel=.002, fine=2)
            if what == "glass":
                k.box((w, h, .006), mid, GLASS, bevel=0)
            elif what == "frost":
                k.box((w, h, .008), mid, Mat("plastic", "c4cec8", glow=.10, wear=0), bevel=0)
            else:
                k.box((w, h, deep), mid, m.shade(.90), bevel=0)
                if raised and w > .1 and h > .1:
                    k.box((w - .07, h - .07, thick - .008), mid, m, bevel=.011)
            x = h1
        k.box((x1 - x, b - a, thick), ((x1 + x) / 2, (a + b) / 2, 0), m, bevel=.0025)
        y = b
    if H + .01 - y > .004:
        k.box((x1 - x0, H + .01 - y, thick), ((x0 + x1) / 2, (H + .01 + y) / 2, 0), m, bevel=.0025)


def hinges(k, m=BRASS, ys=(.25, 1.05, 1.85)):
    for y in ys:
        k.cyl(.0085, .10, (.004, y, -.024), m, sides=10, bevel=.002, fine=2)
        k.ball(.0095, (.004, y + .053, -.024), m, 8, fine=1)
        k.box((.004, .10, .036), (.009, y, 0), m, bevel=.0008, fine=1)


def knob(k, m=BRASS, y=1.0, x=1.065, bolt=True, lever=False, thick=.042):
    for s, t in SIDES:
        k.push((x, y, s * thick / 2), (0, t, 0))
        k.lathe([(0, .012), (.014, .012), (.030, .006), (.032, 0)][::-1], (0, 0, 0), m, (90, 0, 0), sides=20, fine=2)
        if lever:
            k.cyl(.011, .050, (0, 0, .028), m, (90, 0, 0), sides=12, bevel=.002)
            e = -1 if s > 0 else 1
            k.tube([(0, 0, .050), (e * .025, 0, .054), (e * .085, .002, .054), (e * .112, -.004, .050)], .0085, m, 8)
        else:
            k.lathe([(.010, 0), (.010, .024), (.020, .030), (.0285, .042), (.0285, .052), (.020, .062), (0, .065)], (0, 0, 0), m, (90, 0, 0), sides=20)
        if bolt:
            k.lathe([(.029, 0), (.028, .010), (.024, .014), (0, .014)], (0, .15, 0), m, (90, 0, 0), sides=20, fine=2)
            if s > 0:
                k.cyl(.009, .004, (0, .15, .0155), m.shade(.75), (90, 0, 0), sides=12, bevel=.001, fine=1)
                k.box((.0022, .010, .001), (0, .15, .0180), BLACK, bevel=0, fine=1)
            else:
                k.box((.010, .034, .016), (0, .15, .021), m, (0, 0, 20), bevel=.003, fine=2)
        k.pop()
    k.box((.003, .085, .024), (1.1305, y, 0), m, bevel=.0008, fine=1)
    k.box((.014, .018, .012), (1.133, y, 0), m, bevel=.003, fine=1)


def slot(k, m, y=.86, x=X):
    """For letters."""
    for s, t in SIDES:
        k.push((x, y, s * .021), (0, t, 0))
        k.box((.28, .072, .008), (0, 0, .002), m, bevel=.003, fine=2)
        k.box((.225, .038, .006), (0, .002, .007), m.shade(1.12), (-6, 0, 0), bevel=.002, fine=2)
        if s > 0:
            k.text("LETTERS", .014, (0, -.0045, .0108), m.shade(.45), font=SANS, depth=0, fine=1)
        for e in (-1, 1):
            k.screw((e * .127, 0, .006), .0045, m, (90, 0, 0))
        k.pop()


def peep(k, m, y=1.55, x=X):
    for s, t in SIDES:
        k.push((x, y, s * .021), (0, t, 0))
        k.cyl(.010, .005, (0, 0, .002), m, (90, 0, 0), sides=14, bevel=.0015, fine=1)
        k.cyl(.0055, .002, (0, 0, .005), BLACK, (90, 0, 0), sides=10, bevel=0, fine=1)
        k.pop()


def knocker(k, m, y=1.36, x=X):
    k.push((x, y, .021))
    k.lathe([(.030, 0), (.029, .008), (.016, .016), (0, .018)], (0, .045, 0), m, (90, 0, 0), sides=18, fine=2)
    k.tube([(math.sin(a) * .036, .045 - .036 + math.cos(a) * .036, .020) for a in [TAU * i / 20 for i in range(20)]], .006, m, 8, close=True, fine=2)
    k.lathe([(.014, 0), (.013, .010), (0, .012)], (0, -.030, 0), m, (90, 0, 0), sides=12, fine=2)
    k.pop()


def number(k, t, y, x=X, m=BRASS, h=.075, z=.021):
    k.text(t, h, (x, y - h * .5, z), m, font=HEAVY, depth=.006, fine=2)


def kick(k, m=BRASS, h=.17, both=False):
    for s, t in SIDES if both else SIDES[:1]:
        k.push((X, .03 + h / 2, s * .021), (0, t, 0))
        k.box((1.04, h, .0025), (0, 0, .001), m, bevel=.0008)
        for i in range(5):
            for e in (-1, 1):
                k.screw((-.49 + i * .245, e * (h / 2 - .014), .0024), .0045, m, (90, 0, 0))
        k.pop()


def lace(k, x0, x1, y0, y1, c="e8e2d2"):
    """A curtain on the inside of a window."""
    n = (26, 12, 4)[k.lod]
    pts = [x0 + (x1 - x0) * i / n for i in range(n + 1)]
    k.loft([[(x, y, -.030 - .006 * (1 + math.sin(i * 2.0)) * (1 if y < y1 else .3)) for i, x in enumerate(pts)] for y in (y0, (y0 + y1) / 2, y1)], FABRIC.of(c), caps=False, close=False)
    rod(k, (x0 - .02, y1, -.034), (x1 + .02, y1, -.034), .004, BRASS, 6, fine=2)


def front(k, n, m):
    """Front doors: 0 six panels, 1 craftsman, 2 half glass and lace, 3 a fan over four panels, 4 boards and straps, 5 three slits."""
    metal = (BRASS, IRON, BRASS, CHROME, IRON, STEEL)[n]
    no = ("214", "8", "1907", "36", "52", "440")[n]
    a, b, c, d = .13, .52, .62, 1.01
    if n == 0:
        leaf(k, m, [(.23, .72, [(a, b, "panel"), (c, d, "panel")]), (.92, 1.58, [(a, b, "panel"), (c, d, "panel")]), (1.68, 1.94, [(a, b, "panel"), (c, d, "panel")])])
        slot(k, metal, .82)
        peep(k, metal, 1.70)
        number(k, no, 1.63, h=.06)
        kick(k, metal, .15)
    elif n == 1:
        leaf(k, m, [(.20, 1.36, [(a, .535, "panel"), (.605, d, "panel")]), (1.52, 1.93, [(a, .40, "glass"), (.435, .705, "glass"), (.74, d, "glass")])], raised=False)
        k.box((1.00, .035, .060), (X, 1.465, .045), m, bevel=.004)
        for i in range(11):
            k.box((.045, .028, .030), (.13 + i * .088, 1.434, .034), m.shade(.95), bevel=.003, fine=2)
        for i in range(3):                            # leaded
            x0 = .13 + i * .305
            for q in (1.62, 1.83):
                k.box((.27, .006, .010), (x0 + .135, q, 0), IRON, bevel=0, fine=1)
            k.box((.006, .41, .010), (x0 + .135, 1.725, 0), IRON, bevel=0, fine=1)
        number(k, no, 1.12, m=metal, h=.10)
        slot(k, metal, .90)
    elif n == 2:
        leaf(k, m, [(.22, .80, [(a, b, "panel"), (c, d, "panel")]), (.98, 1.92, [(a, d, "glass")])])
        for x in (.42, .72):
            k.box((.018, .94, .030), (x, 1.45, 0), m, bevel=.003)
        for y in (1.29, 1.61):
            k.box((.88, .018, .030), (X, y, 0), m, bevel=.003)
        lace(k, a, d, 1.0, 1.90)
        slot(k, metal, .89)
        number(k, no, 2.0, h=.05)
    elif n == 3:
        leaf(k, m, [(.23, .80, [(a, b, "panel"), (c, d, "panel")]), (.95, 1.50, [(a, b, "panel"), (c, d, "panel")]), (1.62, 1.92, [(.17, .97, "frost")])])
        for s, t in SIDES:                            # the fan: wood over the corners, spokes
            k.push((X, 1.62, s * .016), (0, t, 0))
            for e in (-1, 1):
                arc_ = [(e * .40 * math.cos(math.radians(q)), .30 * math.sin(math.radians(q))) for q in range(0, 91, 10)]
                k.cut(arc_ + [(e * .402, .302)], .020, (0, 0, 0), m, bevel=.002)
            for q in (30, 60, 90, 120, 150):
                g = math.radians(q)
                rod(k, (0, 0, 0), (.39 * math.cos(g), .29 * math.sin(g), 0), .007, m, 6, fine=2)
            k.lathe([(.055, 0), (.050, .010), (0, .012)], (0, .012, -.004), m, (90, 0, 0), sides=20, fine=2)
            k.pop()
        knocker(k, metal, 1.30)
        peep(k, metal, 1.55)
        slot(k, metal, .875)
        number(k, no, 1.985, m=metal, h=.05)
        kick(k, metal, .15)
    elif n == 4:
        for i in range(7):
            k.box((.157, H, .038), (.0885 + i * .1605, H / 2 + .01, 0), m.shade((1, .92, 1.04, .96, 1.02, .90, .98)[i]), bevel=.004)
        for y in (.32, 1.02, 1.80):
            k.box((1.08, .13, .022), (X, y, -.028), m.shade(.9), bevel=.004)
        for y in (.32, 1.80):
            k.cut([(0, -.030), (.62, -.018), (.68, -.040), (.74, 0), (.68, .040), (.62, .018), (0, .030)], .005, (.02, y, .0215), IRON, bevel=.001)
            for i in range(5):
                k.ball(.010, (.07 + i * .135, y, .024), IRON, 10, squash=(1, 1, .6), fine=2)
        k.box((.24, .30, .050), (X, 1.50, 0), IRON, bevel=.005)
        k.box((.19, .25, .054), (X, 1.50, 0), Mat("plastic", "c8a860", glow=.25, wear=0), bevel=0)
        for i in range(3):
            rod(k, (X - .055 + i * .055, 1.37, .034), (X - .055 + i * .055, 1.63, .034), .006, IRON, 8, fine=2)
        number(k, no, 1.24, m=IRON, h=.085, z=.019)
        slot(k, IRON, .72)
        for i in range(7):
            for y in (.30, .34, 1.00, 1.04):
                k.ball(.0045, (.0885 + i * .1605, y, .0195), IRON, 6, fine=1)
    else:
        k.box((W, H, .042), (X, H / 2 + .01, 0), m, bevel=.003)
        for i in range(3):
            y = 1.12 + i * .27
            w = .26 + i * .13
            for s in (-1, 1):
                k.box((w + .05, .125, .012), (.20 + w / 2, y, s * .021), m.shade(.9), bevel=.003)
            k.box((w, .075, .058), (.20 + w / 2, y, 0), Mat("plastic", "d8b878", glow=.30, wear=0), bevel=0)
        number(k, no, .86, x=.33, m=metal, h=.10)
        peep(k, metal, 1.55, .86)
        kick(k, metal, .20)
        slot(k, metal, .60)
    hinges(k, metal)
    knob(k, metal, lever=n == 5)
    k.box((1.10, .030, .030), (X, .028, .030), metal if n != 4 else IRON, bevel=.004, fine=2)              # keeps the rain out


@f_("front_door", 6)
def front_door(k, n):
    front(k, n, A)


@f_("front_door_oak", 6)
def front_door_oak(k, n):
    front(k, n, OAK.of(("8a5a30", "7a4a24", "96683a", "80522c", "6e4626", "8c5e34")[n]))


@f_("room_door", 6)
def room_door(k, n):
    """Between rooms: 0 six panels, 1 plain, 2 two panels, 3 five boards across, 4 with a robe on it, 5 somebody's room."""
    a, b, c, d = .12, .52, .62, 1.02
    metal = (BRASS, STEEL, CHROME, BRASS, STEEL, BRASS)[n]
    if n in (0, 4):
        leaf(k, A, [(.22, .80, [(a, b, "panel"), (c, d, "panel")]), (.95, 1.55, [(a, b, "panel"), (c, d, "panel")]), (1.66, 1.93, [(a, b, "panel"), (c, d, "panel")])], thick=.036)
    elif n in (1, 5):
        k.box((W, H, .036), (X, H / 2 + .01, 0), A, bevel=.002)
    elif n == 2:
        leaf(k, A, [(.22, .86, [(a, d, "panel")]), (1.02, 1.93, [(a, d, "panel")])], thick=.036)
    else:
        leaf(k, A, [(.19 + i * .372, .47 + i * .372, [(a, d, "panel")]) for i in range(5)], thick=.036, raised=False)
    hinges(k, metal)
    knob(k, metal, bolt=False, lever=n in (1, 2), thick=.036)
    if n == 4:                                        # the robe is on the inside
        k.push((X, 1.74, -.020), (0, 180, 0))
        k.box((.20, .035, .010), (0, 0, .004), metal, bevel=.003)
        for x in (-.06, .06):
            k.tube([(x, 0, .008), (x, -.020, .030), (x, -.006, .050), (x, .012, .052)], .005, metal, 7)
        cloth = FABRIC.of("6a7a94")
        k.soft((.36, .30, .09), (0, -.17, .055), cloth, (0, 0, 0), .3, .45, rough=.010, n=7)
        k.soft((.42, .82, .10), (.01, -.66, .058), cloth, (0, 0, 2), .22, .4, rough=.014, n=9)
        for e in (-1, 1):
            k.soft((.11, .56, .09), (e * .20, -.46, .060), cloth.shade(.93), (0, 0, e * 7), .3, .5, rough=.008, n=6)
        k.tube([(-.20, -.56, .108), (0, -.58, .118), (.05, -.57, .118), (.07, -.82, .110)], .012, cloth.shade(.7), 6, flat=.4, fine=2)
        k.pop()
    elif n == 5:
        k.push((X, 1.50, .018), (0, 0, -4))
        k.box((.30, .20, .002), (0, 0, .001), PAPER.of("e8c83a"), bevel=0)
        k.text("KEEP OUT", .040, (0, .030, .0025), PAINT.of("1a1a1c"), font=HEAVY, depth=0, fine=2)
        k.text("THIS MEANS YOU, DEREK", .015, (0, -.040, .0025), PAINT.of("a8241c"), font=SANS, depth=0, fine=1)
        k.pop()
        for i, (x, y, q) in enumerate(((.30, 1.22, "e85a4a"), (.80, 1.30, "4a9ad8"), (.42, 1.10, "58b868"), (.70, .98, "e8a03a"), (.86, 1.72, "b868c8"))):       # stickers
            k.lathe([(.034, 0), (.034, .001), (0, .001)], (x, y, .018), PAPER.of(q), (90, 0, 0), sides=5 + i, fine=2)
        k.box((.50, .13, .0015), (X + .05, .70, .019), A.of("b8b4aa"), (0, 0, 7), bevel=0, fine=2)       # where it was kicked


@f_("staff_door", 4)
def staff_door(k, n):
    """In shops, to the back: 0 STAFF ONLY and a plate, 1 swings with a round window, 2 a narrow pane, 3 an office."""
    c = A
    k.box((W, H, .042), (X, H / 2 + .01, 0), c, bevel=.003) if n != 2 else leaf(k, c, [(1.02, 1.80, [(.80, .96, "glass")])])
    kick(k, STEEL, (.24, .50, .20, .22)[n], both=True)
    hinges(k, STEEL)
    for s, t in SIDES:
        k.push((0, 0, s * .021), (0, t, 0))
        e = 1 if s > 0 else -1
        if n == 1:
            k.lathe([(.185, 0), (.180, .012), (.150, .014), (.150, .002)], (e * X, 1.50, 0), STEEL, (90, 0, 0), sides=32)
            k.lathe([(0, .004), (.152, .004)][::-1], (e * X, 1.50, 0), Mat("chrome", "2a3a3e"), (90, 0, 0), sides=28)
            for i in range(8):
                q = TAU * i / 8
                k.screw((e * X + math.cos(q) * .167, 1.50 + math.sin(q) * .167, .013), .005, CHROME, (90, 0, 0))
        if n in (0, 1):
            k.box((.10, .40, .003), (e * 1.02, 1.12, .001), STEEL, bevel=.001)
            for i in (-1, 1):
                for j in (-1, 1):
                    k.screw((e * 1.02 + i * .040, 1.12 + j * .185, .003), .004, CHROME, (90, 0, 0))
        k.pop()
    if n == 2:                                        # wire in the glass
        for i in range(9):
            k.box((.16, .0015, .0015), (.88, 1.06 + i * .086, .004), STEEL, bevel=0, fine=1)
        for i in range(3):
            k.box((.0015, .78, .0015), (.84 + i * .040, 1.41, .004), STEEL, bevel=0, fine=1)
    if n != 1:
        knob(k, STEEL, bolt=n != 3, lever=True)
    words = (("STAFF ONLY", "b8281c"), None, ("NO ENTRY", "b8281c"), ("OFFICE", "24507a"))[n]
    if words:
        k.push(((X, .42, X)[n - 1 if n else 0], 1.58, .021))
        k.box((.44, .15, .004), (0, 0, .002), PLASTIC.of(words[1]), bevel=.002)
        k.text(words[0], .046, (0, -.010 if n != 3 else .018, .0045), WHITE, font=HEAVY, depth=0, fine=2)
        if n == 3:
            k.text("KNOCK, THEN REGRET IT", .012, (0, -.040, .0045), WHITE, font=SANS, depth=0, fine=1)
        k.pop()
    if n == 0:                                        # the week on the inside
        k.push((X, 1.50, -.021), (0, 180, 0))
        k.box((.215, .28, .001), (0, 0, .001), PAPER, (0, 0, 2), bevel=0)
        k.text("SHIFTS", .018, (0, .105, .002), PAINT.of("1a1a1c"), font=HEAVY, depth=0, fine=1)
        for i in range(8):
            k.box((.185, .0012, .0004), (0, .085 - i * .026, .002), BLACK, bevel=0, fine=1)
            for j in range(5):
                if (i * 3 + j * 5) % 7 < 3 and i < 7:
                    k.box((.026, .012, .0004), (-.070 + j * .036, .072 - i * .026, .002), PAINT.of(("6aa0c8", "d88a5a", "7ab06a")[(i + j) % 3]), bevel=0, fine=1)
        k.pop()
    if n in (0, 2):                                   # shuts by itself
        k.box((.24, .055, .055), (.24, 1.99, -.050), STEEL.of("8a8c8c"), bevel=.006, fine=2)
        rod(k, (.32, 2.025, -.050), (.60, 2.045, -.10), .007, STEEL, 6, fine=2)


@f_("glass_door", 6)
def glass_door(k, n):
    """Shops: 0..2 aluminum, 3 wood painted, 4 a brass bar, 5 stickers all over."""
    m = (Mat("chrome", "3a3c3e"), Mat("chrome", "a8aaac"), PAINT.of("1f2224"), PAINT.of("2f4a3c"), PAINT.of("16181a"), Mat("chrome", "8a7a5a"))[n]
    side, foot = (.055, .20) if n != 3 else (.11, .52)
    for x in (.01 + side / 2, 1.13 - side / 2):
        k.box((side, H, .044), (x, H / 2 + .01, 0), m, bevel=.003)
    k.box((W - side * 2, foot, .044), (X, foot / 2 + .01, 0), m, bevel=.003)
    k.box((W - side * 2, .085, .044), (X, H - .0325, 0), m, bevel=.003)
    k.box((W - side * 2, H - .085 - foot, .008), (X, (H - .085 + foot) / 2 + .01, 0), GLASS, bevel=0)
    for e in (-1, 1):                                 # rubber round the glass
        k.box((.008, H - .1 - foot, .020), (X + e * (W / 2 - side - .004), (H - .085 + foot) / 2, 0), RUBBER, bevel=0, fine=2)
    if n == 3:
        for s in (-1, 1):
            k.box((.78, .36, .010), (X, .29, s * .022), m.shade(.85), bevel=.004)
            k.box((.70, .28, .012), (X, .29, s * .026), m, bevel=.008, fine=2)
    pull = BRASS if n in (3, 4) else CHROME
    for s, t in SIDES:
        k.push((0, 0, s * .022), (0, t, 0))
        e = 1 if s > 0 else -1
        if s > 0:                                     # pulled from the street
            top = 1.55 if n == 4 else 1.30
            k.tube([(e * 1.055, .86, 0), (e * 1.055, .86, .055), (e * 1.055, .90, .070), (e * 1.055, top - .04, .070), (e * 1.055, top, .055), (e * 1.055, top, 0)], .012, pull, 10)
        else:                                         # pushed from inside
            k.tube([(e * .10, 1.02, 0), (e * .10, 1.02, .045), (e * .14, 1.02, .060), (e * 1.00, 1.02, .060), (e * 1.04, 1.02, .045), (e * 1.04, 1.02, 0)], .014, pull, 10)
        k.text("PULL" if s > 0 else "PUSH", .022, (e * .95, 1.10 if s < 0 else 1.36, -.0165), WHITE, font=HEAVY, depth=0, fine=2)
        k.pop()
    k.lathe([(.018, 0), (.017, .008), (0, .009)], (1.10, .74, .022), pull, (90, 0, 0), sides=16, fine=2)
    hinges(k, STEEL, (.14, 1.95))
    k.box((.26, .055, .050), (.25, 2.00, -.045), STEEL.of("8a8c8c"), bevel=.006, fine=2)
    rod(k, (.34, 2.03, -.050), (.62, 2.045, -.10), .007, STEEL, 6, fine=2)
    # What is stuck on the inside of the glass and read from outside. OPEN or CLOSED hangs beside it, that the game does itself.
    z = .0052
    rules = (("NO SMOKING", "NO REFUNDS", "NO SHOES, NO PROBLEM"), ("DOGS WELCOME", "OWNERS ON A LEASH", ""), ("SHAKE OFF YOUR", "UMBRELLA OUTSIDE", ""), ("PLEASE", "MIND THE STEP", "THERE IS NO STEP"), ("CAMERAS IN USE", "CLERKS TOO", ""), ("BELL IS BROKEN", "SO ARE WE", "JUST PUSH"))[n]
    k.push((.36, 1.40, z))
    for i, t in enumerate(rules):
        if t:
            k.text(t, .021, (0, .030 - i * .035, 0), WHITE, font=SANS, depth=0, fine=1)
    k.pop()
    for i, c in enumerate(("1f3a7a", "c8a02a", "d8d4c8")):                                        # cards they take
        k.box((.062, .040, .0012), (.21 + i * .072, .62 if n != 3 else .70, z), PLASTIC.of(c), bevel=0, fine=2)
        k.box((.062, .009, .0004), (.21 + i * .072, .628 if n != 3 else .708, z + .0009), WHITE if i != 2 else PAINT.of("b8281c"), bevel=0, fine=1)
    if n == 5:
        r = k.r
        for i in range(17 if k.lod < 2 else 6):
            x, y = r.uniform(.15, .98), r.uniform(.32, .95)
            c = ("e84a3a", "2a8ad8", "f0c02a", "3aa85a", "f0ead8", "1a1a1c", "b85ac8")[i % 7]
            if i % 3 == 0:
                k.lathe([(.035, 0), (.035, .001), (0, .001)], (x, y, z + i * .0001), PAPER.of(c), (90, 0, 0), sides=18)
                k.text(("CRAB", "NO", "KHAL", "!!", "WET", "93")[i // 3 % 6], .017, (x, y - .008, z + .0014 + i * .0001), WHITE if i % 7 not in (2, 4) else BLACK, font=HEAVY, depth=0, fine=1)
            else:
                k.box((r.uniform(.06, .13), r.uniform(.035, .07), .001), (x, y, z + i * .0001), PAPER.of(c), (0, 0, r.uniform(-25, 25)), bevel=0)


@f_("steel_door", 3)
def steel_door(k, n):
    """Docks and warehouses."""
    k.box((W, H, .044), (X, H / 2 + .01, 0), A, bevel=.003)
    kick(k, PAINT.of("8a8c8a"), .28, both=True)
    hinges(k, STEEL, (.25, 1.05, 1.85))
    for s, t in SIDES:
        k.push((0, 0, s * .022), (0, t, 0))
        e = 1 if s > 0 else -1
        if s > 0:
            k.box((.075, .30, .004), (e * 1.05, 1.05, .001), STEEL, bevel=.001)
            k.tube([(e * 1.05, .95, .002), (e * 1.05, .95, .050), (e * 1.05, 1.15, .050), (e * 1.05, 1.15, .002)], .010, STEEL, 8)
            k.cyl(.015, .010, (e * 1.05, 1.26, .004), BRASS, (90, 0, 0), sides=14, bevel=.002, fine=2)
        else:                                         # out in a hurry
            k.box((.95, .065, .030), (e * X, 1.02, .034), Mat("chrome", "9a9c9a"), bevel=.006)
            k.box((.60, .045, .014), (e * (X - .05), 1.02, .054), PAINT.of("a8241c"), bevel=.004)
            for x in (.12, 1.03):
                k.box((.11, .10, .055), (e * x, 1.02, .026), CAST.of("3a3c3e"), bevel=.006)
            k.text("PUSH", .024, (e * (X - .05), 1.011, .0615), WHITE, font=HEAVY, depth=0, fine=1)
        k.pop()
    no = ("DOOR 2", "DOOR 7", "OFFICE")[n]
    k.text(no, .085, (.34, 1.78, .0225), WHITE.shade(.8), font=HEAVY, depth=0, fine=2)
    k.push((.30, 1.42, .022), (0, 0, (0, 1.5, -2)[n]))
    k.box((.36, .16, .003), (0, 0, .001), PAINT.of(("d8a01c", "d8d4c8", "2a5a8a")[n]), bevel=.001)
    for i, t in enumerate((("CAUTION", "FORKLIFTS DON'T LOOK"), ("DRIVERS", "RING ONCE. ONCE."), ("DELIVERIES", "BEFORE 3, SMILING"))[n]):
        k.text(t, (.032, .019)[i], (0, .018 - i * .050, .003), WHITE if n == 2 else BLACK, font=(HEAVY, SANS)[i], depth=0, fine=1)
    k.pop()
    for i in range(3 + n):                            # rust where it is wet
        x = .10 + (i * 37 % 90) / 100
        k.box((.06 + i * .02, .010 + i * .004, .0008), (x, .325 + (i % 2) * .008, .0225), RUST, bevel=0, fine=2)
    k.box((.26, .055, .050), (.25, 2.00, -.045), STEEL.of("8a8c8c"), bevel=.006, fine=2)


@f_("back_door", 5)
def back_door(k, n):
    """On the alley: heavy, dented, written on."""
    r = k.r
    k.box((W, H, .046), (X, H / 2 + .01, 0), A, bevel=.003)
    kick(k, PAINT.of("7a7c78"), .34, both=n % 2 == 0)
    hinges(k, STEEL)
    k.push((0, 0, .023))
    k.box((.13, .30, .005), (1.02, 1.05, .002), STEEL, bevel=.0015)                               # against crowbars
    k.box((.035, .62, .010), (1.115, 1.10, .004), STEEL, bevel=.002)
    for y in (.93, 1.17):
        for x in (.975, 1.065):
            k.bolt((x, y, .005), .008, CHROME, (90, 0, 0))
    k.tube([(1.02, .96, .004), (1.02, .96, .050), (1.02, 1.06, .058), (1.02, 1.14, .050), (1.02, 1.14, .004)], .009, STEEL, 8)
    k.lathe([(.021, 0), (.020, .010), (.013, .013), (0, .013)], (1.02, 1.30, 0), BRASS, (90, 0, 0), sides=18)
    k.box((.0025, .012, .001), (1.02, 1.30, .0135), BLACK, bevel=0, fine=1)
    k.cyl(.011, .006, (X, 1.58, .002), CHROME, (90, 0, 0), sides=14, bevel=.0015, fine=2)
    if n == 0:
        k.box((.40, .14, .003), (X, 1.40, .001), PAINT.of("d8d4c8"), (0, 0, -1.5), bevel=.001)
        k.text("NO DELIVERIES", .030, (X, 1.412, .003), PAINT.of("a8241c"), (0, 0, -1.5), font=HEAVY, depth=0, fine=2)
        k.text("AFTER 4. WE MEAN IT", .020, (X, 1.365, .003), BLACK, (0, 0, -1.5), font=SANS, depth=0, fine=1)
    elif n == 1:                                      # a hasp and what hangs in it
        k.box((.20, .045, .006), (1.00, 1.55, .003), STEEL, bevel=.002)
        k.tube([(.95, 1.545, .010), (.95, 1.545, .034), (.95, 1.52, .034)], .005, STEEL, 6)
        k.tube([(.928, 1.50, .030), (.928, 1.535, .030), (.95, 1.553, .030), (.972, 1.535, .030), (.972, 1.50, .030)], .006, CHROME, 8)
        k.box((.065, .055, .026), (.95, 1.472, .030), BRASS, bevel=.006)
        k.cyl(.006, .002, (.95, 1.465, .0438), BLACK, (90, 0, 0), sides=8, bevel=0, fine=1)
    elif n == 2:                                      # a small window with a grille
        k.box((.32, .32, .012), (X, 1.60, .004), STEEL, bevel=.003)
        k.box((.25, .25, .004), (X, 1.60, .011), Mat("plastic", "2a3436", wear=0), bevel=0)
        for i in range(5):
            rod(k, (X - .11 + i * .055, 1.47, .022), (X - .11 + i * .055, 1.73, .022), .005, STEEL, 6)
        for y in (1.52, 1.68):
            rod(k, (X - .13, y, .022), (X + .13, y, .022), .005, STEEL, 6, fine=2)
    elif n == 3:                                      # someone looks out of here
        k.box((.30, .10, .010), (X, 1.60, .004), CAST, bevel=.003)
        k.box((.26, .065, .008), (X, 1.60, .010), STEEL.shade(.7), bevel=.002)
        for e in (-1, 1):
            k.box((.32, .012, .016), (X, 1.60 + e * .042, .008), CAST, bevel=.002, fine=2)
        k.text("RING", .040, (.22, 1.22, .001), WHITE, font=HEAVY, depth=0, fine=2)
        k.tube([(.22, 1.20, .001), (.22, 1.13, .001)], .004, WHITE, 4, fine=1)
    else:
        for i, (t, c, x, y, h, a) in enumerate((("VOLE", "3a7ad8", .50, 1.42, .17, 6), ("KSR", "e8e4d8", .34, .78, .10, -5), ("rent is due", "c83a8a", .62, 1.72, .045, 3))):
            k.text(t, h, (x, y, .001 + i * .0004), PAINT.of(c), (0, 0, a), font=HEAVY, depth=0, fine=2)
        for i in range(5):
            k.box((.007, .05 + i * .026, .0006), (.30 + i * .11, 1.38 - i * .013, .001), PAINT.of("3a7ad8"), bevel=0, fine=1)        # it ran
    for i in range(4):                                # rust and what boots left
        k.box((r.uniform(.05, .16), r.uniform(.008, .020), .0006), (r.uniform(.1, 1.0), .385 + r.uniform(0, .02), .0006), RUST, bevel=0, fine=2)
        k.box((r.uniform(.05, .12), r.uniform(.02, .05), .0006), (r.uniform(.2, .95), r.uniform(.42, .60), .0006), A.shade(.65), (0, 0, r.uniform(-30, 30)), bevel=0, fine=1)
    k.pop()
    k.push((0, 0, -.023), (0, 180, 0))                # inside: a bar and two bolts
    k.box((.95, .065, .030), (-X, 1.02, .034), Mat("chrome", "9a9c9a"), bevel=.006)
    for x in (.12, 1.03):
        k.box((.11, .10, .055), (-x, 1.02, .026), CAST.of("3a3c3e"), bevel=.006)
    for y in (.40, 1.72):
        k.box((.16, .045, .008), (-1.02, y, .004), STEEL, bevel=.002, fine=2)
        rod(k, (-1.12, y, .018), (-.95, y, .018), .009, STEEL, 8, fine=2)
    k.box((.30, .10, .003), (-X, 1.60, .001), PLASTIC.of("1f7a3a"), bevel=.001)
    k.text("EXIT", .055, (-X, 1.572, .003), WHITE, font=HEAVY, depth=0, fine=2)
    k.pop()


@f_("board_gate", 3)
def board_gate(k, n):
    """Garden and alley: seven boards, a Z behind them."""
    c = RAW.of(("a08a6c", "8a8478", "7a5a3a")[n])
    r = k.r
    for i in range(8):
        h = 2.0 + r.uniform(-.012, .012) - (.16 if n == 2 and i == 5 else 0)
        x = .082 + i * .1405
        top = ([(-.066, h), (0, h + .045), (.066, h)] if n == 0 else [(-.066, h), (-.040, h + .028), (.040, h + .028), (.066, h)])
        k.cut([(-.066, 0), (.066, 0)] + top[::-1], .022, (x, .04, .012), c.shade(r.uniform(.8, 1.12)), bevel=.002)
        for y in (.40, 1.70):
            for e in (-1, 1):
                k.cyl(.004, .003, (x + e * .030, y + e * .02, .0245), STEEL, (90, 0, 0), sides=6, bevel=0, fine=1)
    for y in (.40, 1.70):
        k.box((1.10, .095, .030), (X, y, -.016), c.shade(.85), bevel=.003)
    k.push((X, 1.05, -.016), (0, 0, math.degrees(math.atan2(1.20, 1.0))))
    k.box((1.50, .085, .028), (0, 0, 0), c.shade(.8), bevel=.003)
    k.pop()
    for y in (.40, 1.70):
        k.cut([(0, -.032), (.36, -.012), (.39, 0), (.36, .012), (0, .032)], .005, (.02, y, .0265), IRON, bevel=.001)
        k.cyl(.011, .085, (.004, y, .016), IRON, sides=10, bevel=.002)
        for i in range(3):
            k.ball(.0085, (.07 + i * .11, y, .029), IRON, 8, squash=(1, 1, .5), fine=2)
    k.box((.045, .17, .005), (1.06, 1.05, .026), IRON, bevel=.0015)                                # a thumb latch
    k.tube([(1.06, .98, .028), (1.06, .98, .058), (1.06, 1.08, .062), (1.06, 1.11, .028)], .007, IRON, 8)
    k.box((.022, .030, .020), (1.06, 1.125, .040), IRON, (20, 0, 0), bevel=.004, fine=2)
    if n == 0:
        k.push((.50, 1.44, .024), (0, 0, 2))
        k.box((.30, .20, .004), (0, 0, .002), PAINT.of("d8d4c8"), bevel=.001)
        k.text("BEWARE", .038, (0, .035, .0045), PAINT.of("a8241c"), font=HEAVY, depth=0, fine=2)
        k.text("OF THE GOOSE", .024, (0, -.030, .0045), BLACK, font=HEAVY, depth=0, fine=2)
        k.pop()


@f_("steel_gate", 1)
def steel_gate(k, n):
    m = PAINT.of("35493f")
    for x in (.04, 1.10):
        k.box((.06, 1.96, .06), (x, 1.04, 0), m, bevel=.004)
    for y in (.10, 1.10, 1.99):
        k.box((1.02, .06, .05), (X, y, 0), m, bevel=.004)
    for x0, x1, y0, y1 in ((.08, 1.06, .14, 1.06), (.08, 1.06, 1.14, 1.95)):
        k.box((x1 - x0, y1 - y0, .004), ((x0 + x1) / 2, (y0 + y1) / 2, 0), m.shade(.8), bevel=0)
        for i in range(9):
            k.box((.028, y1 - y0, .014), (x0 + .055 + i * .109, (y0 + y1) / 2, 0), m.shade(.95), bevel=.003, fine=2)
    for i in range(9):                                # nobody climbs this for fun
        k.cut([(-.012, 0), (.012, 0), (0, .085)], .012, (.10 + i * .118, 2.02, 0), m, bevel=.001)
    for y in (.35, 1.75):
        k.cyl(.016, .14, (.004, y, 0), STEEL, sides=12, bevel=.003)
    k.box((.10, .22, .12), (1.05, 1.02, 0), STEEL.of("6a6e70"), bevel=.006)
    for s, t in SIDES:
        k.push((1.05, 1.02, s * .06), (0, t, 0))
        k.cyl(.016, .008, (0, .05, .002), BRASS, (90, 0, 0), sides=14, bevel=.002, fine=2)
        k.tube([(0, -.04, 0), (0, -.04, .040), ((-1 if s > 0 else 1) * .09, -.04, .045)], .009, STEEL, 8)
        k.pop()
    k.box((.46, .22, .003), (.52, 1.55, .009), PAINT.of("d8a01c"), bevel=.001)
    k.text("PRIVATE", .055, (.52, 1.575, .011), BLACK, font=HEAVY, depth=0, fine=2)
    k.text("SMILE FOR THE CAMERA", .024, (.52, 1.495, .011), BLACK, font=SANS, depth=0, fine=1)


@f_("yard_gate", 1)
def yard_gate(k, n):
    """Chain link on a frame, 4.54 wide, slats woven through it."""
    m = STEEL.of("9a9ea0")
    for y in (.16, 1.23, 2.30):
        rod(k, (.03, y, 0), (4.51, y, 0), .030, m, 12)
    for x in (.04, 2.27, 4.50):
        rod(k, (x, .14, 0), (x, 2.32, 0), .032, m, 12)
        k.ball(.036, (x, 2.33, 0), m, 10, fine=2)
    for a, b in ((.07, 2.24), (2.30, 4.47)):
        rod(k, (a, .18, .0), (b, 2.28, 0), .016, m, 8)
    slats = (62, 31, 1)[k.lod]
    for i in range(slats):
        k.box((4.36 / slats * .80 if slats > 1 else 4.36, 2.08, .006), (.09 + 4.36 * (i + .5) / slats, 1.23, 0), PLASTIC.of("1f2f28" if i % 7 else "27382f"), bevel=0)
    if k.lod == 0:
        for i in range(-13, 28):                      # the wire
            for e in (-1, 1):
                p, q = (.07 + i * .16, .18), (.07 + i * .16 + 2.10, 2.28)
                if e < 0:
                    p, q = (p[0], 2.28), (q[0], .18)
                g = (q[1] - p[1]) / (q[0] - p[0])
                if p[0] < .07:
                    p = (.07, p[1] + g * (.07 - p[0]))
                if q[0] > 4.47:
                    q = (4.47, q[1] - g * (q[0] - 4.47))
                if q[0] - p[0] > .05:
                    rod(k, (p[0], p[1], e * .005), (q[0], q[1], e * .005), .0022, m, 3)
    k.push((1.20, 1.55, .034))
    k.box((.80, .46, .004), (0, 0, 0), PAINT.of("d8d4c8"), bevel=.001)
    k.text("GATE SWINGS OUT", .062, (0, .085, .003), PAINT.of("a8241c"), font=HEAVY, depth=0, fine=2)
    k.text("SO DOES THE DOG", .062, (0, -.045, .003), BLACK, font=HEAVY, depth=0, fine=2)
    k.pop()
    k.push((4.43, 1.12, 0))
    k.tube([(.05, .06, .05), (.10, .0, .05), (.06, -.08, .05), (-.02, -.05, .05), (-.02, .05, .05)], .010, STEEL, 6, close=True)
    k.box((.07, .075, .032), (.04, -.13, .055), BRASS, bevel=.007)
    k.pop()
    for x in (2.27, 4.40):
        k.cyl(.06, .035, (x, .07, .05), RUBBER, (0, 0, 90), sides=18, bevel=.006)
        k.box((.05, .10, .07), (x, .13, .03), STEEL, bevel=.004)
