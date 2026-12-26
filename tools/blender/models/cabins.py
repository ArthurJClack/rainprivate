"""What is inside each car of data/cars.json: dash, seats, console, pedals and what its owner left lying about. Car space: the
physics origin, front = -z. The dials are not in it: src/view/car_mesh.gd draws them in the opening left at Space.face.
rims/<car> is its steering wheel, hub at the origin, facing the driver (+z)."""
import math

from kit import CARD, CARPET, CAST, CHROME, FABRIC, FOAM, GLASS, GRIP, LEATHER, PAINT, PAPER, PLASTIC, RUBBER, STEEL, VINYL, WOOD, ZINC, Mat, glow, has
from . import cabin_space, model

F = "C:/Windows/Fonts/"
SANS, NARROW, WIDE = F + "bahnschrift.ttf", F + "impact.ttf", F + "verdanab.ttf"
BLACK = PLASTIC.of("141516")
SATIN = Mat("chrome", "a8abad")
WHITE = Mat("plastic", "d8d8d2", wear=0)

#   dash and lower dash color, seats (fabric, color, insert), look of the dash, trim strip, seat kind, lever, radio, vents, wheel, what lies about
LOOKS = {
    "marquess": ("3a3030", "5c4a44", LEATHER, "6b5548", None, "round", "wood", "lounge", "column", "cassette", "slats", "airbag", ["fir", "cup", "tissues"]),
    "patrol": ("222426", "2c2e30", VINYL, "2a2c30", None, "round", "", "lounge", "column", "cassette", "slats", "airbag", ["police"]),
    "plover": ("3c3f42", "4c4f52", FABRIC, "6a6e72", "50565c", "round", "", "bucket", "stick", "cassette", "slats", "airbag", ["cup", "receipts", "phone"]),
    "wren": ("232527", "2b2d30", FABRIC, "2c2e32", "7a2a26", "round", "", "sport", "stick", "cd", "round", "sport", ["fish", "bottle"]),
    "sleet": ("26282b", "303338", FABRIC, "1f3a78", "28292c", "round", "", "sport", "stick", "cd", "round", "sport", ["gauges", "cup"]),
    "kite": ("5a2f26", "6e3a2e", FABRIC, "7c4234", "5c2e26", "square", "", "sport", "stick", "cassette", "slats", "two", ["tapes"]),
    "timberline": ("4a463e", "5a554a", VINYL, "6a5f4e", None, "square", "", "bench", "column", "dial", "slats", "two", ["gloves", "cup", "clipboard"]),
    "cityworks": ("4a4c4c", "565858", VINYL, "54585a", None, "square", "", "bench", "column", "dial", "slats", "two", ["clipboard", "hat", "cup"]),
    "packmule": ("35383a", "43474a", VINYL, "4e5356", None, "square", "", "captain", "column", "dial", "slats", "airbag", ["clipboard", "cup"]),
    "vandal": ("161617", "1c1c1d", VINYL, "181819", None, "square", "wood", "low", "pistol", "dial", "round", "wood", ["dice"]),
    "estate22": ("2a3038", "39414a", LEATHER, "9a6a3c", None, "square", "", "bucket", "stick", "cassette", "slats", "pad", ["map", "tissues", "cup"]),
    "overlook": ("4c3a2a", "5a4634", LEATHER, "80603c", None, "square", "wood", "bucket", "auto", "cassette", "slats", "two", ["map", "fir", "gloves"]),
    "raijin": ("17181a", "202124", LEATHER, "1a1a1c", "7a1c1c", "slope", "metal", "sport", "paddle", "screen", "round", "flat", ["phone"]),
    "sorano160": ("1c1c1d", "26262a", FABRIC, "1c1d20", "24408a", "square", "", "race", "seq", "none", "slats", "dish", ["rally"]),
    "lumen": ("c9c4ba", "77736c", LEATHER, "cfcac0", None, "slope", "wood", "bucket", "dial", "tablet", "thin", "flat", ["phone", "bottle"]),
    "longliner": ("2c3032", "44494c", VINYL, "2c3a4a", None, "square", "", "driver", "buttons", "none", "round", "bus", ["bus"]),
    "hookline": ("383a3c", "474a4c", VINYL, "3c3e42", None, "square", "", "bench", "column", "dial", "slats", "two", ["clipboard", "gloves", "beacon", "cup"]),
    "lifeline": ("44484a", "54595c", VINYL, "3a4a5c", None, "square", "", "captain", "column", "dial", "slats", "airbag", ["medic", "clipboard"]),
    "patrol_suv": ("222426", "2c2e30", VINYL, "2a2c30", None, "square", "", "captain", "auto", "cassette", "slats", "airbag", ["police"]),
    "patrol_slick": ("1c1e20", "26282a", FABRIC, "26282c", None, "round", "", "lounge", "column", "cassette", "slats", "airbag", ["police"]),
    "fareway": ("222325", "303234", VINYL, "1e1f22", None, "round", "", "lounge", "column", "cassette", "slats", "airbag", ["taxi", "fir", "cup"]),
    "bulwark": ("34383a", "42474a", VINYL, "2c3034", None, "square", "", "captain", "column", "dial", "slats", "two", ["vault", "clipboard", "cup"]),
    "hosewright": ("2c3032", "3c4043", VINYL, "26282c", "8a1c18", "square", "", "captain", "column", "none", "round", "bus", ["fire", "gloves"]),
}


class Space:
    """cabin_space, with the dash where the hands leave room for it."""
    def __init__(self, row):
        self.__dict__.update(vars(cabin_space.of(row)))
        self.edge = self.hub[2] - .15
        self.face = (self.me[0], self.top - .03, self.edge + .03)
        self.T, self.E = self.top, self.edge
        self.high = row["shape"]["height"]
        self.roof = row["shape"]["roof"]


# -------------------------------------------------------------------------------------------------------------- the dash
def along(k, pts, wide, x, mat, bevel=.005, fine=0):
    """A profile of (z, y) pulled out sideways, its middle at x."""
    k.cut([(-z, y) for z, y in pts], wide, (x, 0, 0), mat, (0, 90, 0), bevel=bevel if k.lod < 2 else 0, fine=fine)


def vent(k, at, turn, kind, w=.10, h=.055, dark=BLACK):
    k.push(at, turn)
    if kind == "round":
        r = h * .72
        k.lathe([(r, 0), (r + .004, .008), (r + .009, .010), (r + .012, .004), (r + .012, 0)], (0, 0, 0), SATIN.shade(.6), (90, 0, 0), 24)
        k.cyl(r, .004, (0, 0, .001), dark.shade(.4), (90, 0, 0), sides=20, bevel=0)
        for i in range(4):
            y = r * (i - 1.5) * .46
            k.box((2 * math.sqrt(r * r - y * y) * .96, .003, .012), (0, y, .006), dark, (22, 0, 0), bevel=0, fine=2)
        k.ball(.005, (0, 0, .014), dark, 8, fine=1)
    elif kind == "thin":
        k.box((w * 1.6, .016, .006), (0, 0, .002), dark.shade(.5), bevel=0)
        k.box((w * 1.6, .003, .012), (0, 0, .006), SATIN, bevel=0, fine=2)
    else:
        k.box((w, h, .004), (0, 0, .001), dark.shade(.35), bevel=0)
        for s in (-1, 1):
            k.box((w + .012, .006, .012), (0, s * (h / 2 + .002), .005), dark, bevel=.0015, fine=2)
            k.box((.006, h + .010, .012), (s * (w / 2 + .002), 0, .005), dark, bevel=.0015, fine=2)
        for i in range(5):
            k.box((w - .002, .0025, .012), (0, h * (i - 2) * .2, .005), dark.shade(1.3), (25, 0, 0), bevel=0, fine=2)
        k.box((.010, .010, .010), (w * .1, 0, .012), dark, bevel=.002, fine=1)
    k.pop()


def knob_(k, at, r, mat=BLACK, line="d8d8d2", deep=.014):
    k.lathe([(r * 1.06, 0), (r, .002), (r * .92, deep), (r * .80, deep + .0015), (0, deep + .0015)], at, mat, (90, 0, 0), 20)
    k.box((r * .14, r * .7, .001), (at[0], at[1] + r * .45, at[2] + deep + .002), PAINT.of(line), bevel=0, fine=1)


def radio(k, kind, w):
    """In the middle of the panel, facing +z. Gives back how high it is."""
    if kind == "none":
        return .0
    if kind == "tablet":
        k.box((.25, .165, .014), (0, .015, .035), BLACK.shade(.6), bevel=.005)
        k.pane(.238, .153, (0, .015, .0425), "gps_screen", shine=1.0)
        k.box((.10, .05, .04), (0, .0, .012), BLACK, bevel=.004)
        return .15
    if kind == "screen":
        k.box((.188, .108, .012), (0, 0, .004), BLACK.shade(.6), bevel=.003)
        k.pane(.150, .088, (0, 0, .0108), "gps_screen", shine=.9)
        for s in (-1, 1):
            for i in range(4):
                k.box((.012, .017, .004), (s * .084, .032 - i * .0215, .011), BLACK.shade(1.6), bevel=.001, fine=1)
        return .11
    k.box((.186, .056, .010), (0, 0, .003), BLACK.shade(.7), bevel=.002)
    if kind == "dial":
        k.pane(.105, .034, (0, .004, .0086), "radio_dial", shine=.5)
        for i in range(5):
            k.box((.017, .008, .008), (-.040 + i * .020, -.020, .011), SATIN, bevel=.001, fine=1)
        for s in (-1, 1):
            knob_(k, (s * .074, 0, .008), .013, SATIN, "202020")
    else:
        k.pane(.178, .050, (0, 0, .0086), "radio_cd", shine=.5)
        knob_(k, (-.076, .004, .008), .009, BLACK)
        if kind == "cassette":
            k.box((.104, .015, .004), (.012, -.013, .0092), BLACK.shade(.4), bevel=.001, fine=2)
            k.box((.100, .0035, .003), (.012, -.013, .012), BLACK.shade(2.0), bevel=0, fine=1)
        else:
            k.box((.122, .003, .003), (.008, .016, .0092), BLACK.shade(.2), bevel=0, fine=1)
    return .06


def dash(k, c, look):
    up, low, _, _, _, shape, trim, _, lever, tune, vents, _, _ = look
    A, B = PLASTIC.of(up), PLASTIC.of(low)
    T, E, w = c.T, c.E, c.w
    F0 = c.cowl - .03
    f = min((E - F0) * .5, .06)
    if shape == "round":
        prof = [(F0, T), (E - f, T + .004), (E - .018, T - .004), (E - .003, T - .020), (E, T - .040), (E - .012, T - .15), (F0, T - .15)]
    elif shape == "slope":
        prof = [(F0, T), (E - f, T), (E + .010, T - .030), (E + .014, T - .045), (E - .010, T - .070), (E - .012, T - .15), (F0, T - .15)]
    else:
        prof = [(F0, T), (E - .006, T), (E, T - .006), (E, T - .040), (E - .012, T - .15), (F0, T - .15)]
    left, right = c.face[0] - .19, c.face[0] + .19   # the dials sit in a notch
    along(k, prof, left + w * .9925, (left - w * .9925) / 2, A)
    along(k, prof, w * .9925 - right, (right + w * .9925) / 2, A)
    along(k, [(F0, T), (E - .075, T), (E - .080, T - .15), (F0, T - .15)], .384, c.face[0], A, 0) if E - .10 > F0 else None
    along(k, [(F0, T - .148), (E - .018, T - .148), (E - .010, T - .160), (E - .020, T - .27), (E - .060, T - .345), (F0, T - .36)], w * 1.965, 0, B)
    if k.lod < 2:                                     # a seam, the slot the windshield blows from, the speakers in the corners
        k.box((w * 1.0, .003, .020), (0, T + .003, F0 + .05), BLACK.shade(.4), bevel=0, fine=2)
        for s in (-1, 1):
            k.cut([(x * .11, y * .05) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))], .003, (s * (w - .16), T + .003, F0 + .06), BLACK, (-90, 0, 0), fine=2)

    def face(x, y, out=.0):                           # a place on the front of it
        k.push((x, y, E - .012 * (T - .04 - y) / .11 + out), (6.2, 0, 0))

    # Passenger's side: strip of trim, glovebox.
    x0, x1 = .185, w * .96
    mid, wide = (x0 + x1) / 2, x1 - x0
    strip = {"wood": WOOD.of("6a3a1c"), "metal": SATIN}.get(trim)
    if strip:
        face(mid, T - .115)
        k.box((wide, .028, .006), (0, 0, .002), strip, bevel=.002)
        k.box((wide, .002, .008), (0, .015, .002), CHROME, bevel=0, fine=1)
        k.pop()
    gw = min(wide * .84, .40)
    k.push((mid, T - .212, E - .013), (5.2, 0, 0))
    k.box((gw, .098, .010), (0, 0, .002), B.shade(1.12), bevel=.005)
    k.box((gw + .006, .104, .004), (0, 0, -.001), BLACK.shade(.4), bevel=0, fine=2)
    k.box((.062, .018, .008), (0, .030, .009), BLACK, bevel=.003, fine=2)
    k.cyl(.006, .004, (.045, .030, .008), CHROME, (90, 0, 0), sides=12, bevel=.001, fine=1)
    k.pop()
    if shape != "square" and look[11] in ("airbag", "sport", "flat"):
        k.box((min(wide * .7, .34), .0015, .002), (mid, T + .004, E - f - .004), BLACK.shade(.3), bevel=0, fine=1)
        face(x1 - .075, T - .055 if shape == "round" else T - .09, .001)
        k.text("AIRBAG", .007, (0, 0, .001), PAINT.of("9a9a98"), font=SANS, depth=0, fine=1)
        k.pop()
    for s in (-1, 1):
        face(s * (w - .085), T - .080)
        vent(k, (0, 0, .002), (0, 0, 0), vents, .092, .050)
        k.pop()

    # Around the dials: a hood, cheeks, the back of the box.
    fx, fy, fz = c.face
    k.push((fx, fy, fz - .038))
    r = .012 if shape == "square" else .035
    outer = [(-.206, -.086), (.206, -.086), (.206, .088 - r * .4)] + [(.206 - r + math.cos(math.radians(a)) * r, .102 - r + math.sin(math.radians(a)) * r) for a in (20, 45, 70, 90)]
    if shape != "square":
        outer += [(.10, .110), (0, .113), (-.10, .110)]
    outer += [(-x, y) for x, y in outer[6:2:-1]] + [(-.206, .088 - r * .4)]
    inner = [(-.183, -.078), (-.183, .064), (-.172, .075), (.172, .075), (.183, .064), (.183, -.078)]
    ring = [(-.206, -.086)] + [(-.183, -.086)] + inner[0:] + [(.183, -.086), (.206, -.086)] + outer[2:]
    k.cut(ring, .150, (0, 0, .0), A.shade(.9), bevel=.004 if k.lod < 2 else 0)
    k.box((.372, .012, .10), (0, -.084, -.022), A.shade(.9), bevel=.003)
    k.box((.368, .156, .006), (0, -.004, -.070), BLACK, bevel=0)
    k.pop()
    # Lamp switch by the door, a knob or two.
    lx = -(w - .10)
    if fx - .21 > lx + .02:
        face(lx, T - .135)
        knob_(k, (0, .0, .003), .013, BLACK)
        for i in range(2):
            k.box((.018, .012, .006), (.032 + i * .022, 0, .003), BLACK.shade(1.5), bevel=.0015, fine=1)
        k.pop()

    # The stack in the middle.
    yb = c.floor + (.30 if lever in ("column", "buttons") else .25)
    yt = T - .040
    high = yt - yb
    a = math.degrees(math.atan2(.045, high))
    k.push((0, (yt + yb) / 2, E + .026), (-a, 0, 0))
    sw = .148
    k.box((sw * 2, high, .11), (0, 0, -.055), B if shape != "square" else A, bevel=.010)
    k.box((sw * 2 - .030, high - .040, .003), (0, 0, .0005), strip if strip and shape != "square" else BLACK.shade(1.15), bevel=.001)
    y = high / 2 - .055
    if tune == "tablet":
        radio(k, tune, sw)
        y = -.105
    else:
        for s in (-1, 1):
            vent(k, (s * .066, y, .003), (0, 0, 0), vents, .100, .048)
        y -= .040
        tall = {"screen": .11, "none": 0}.get(tune, .058)
        k.push((0, y - tall / 2 - .004, .002))
        radio(k, tune, sw)
        k.pop()
        y -= tall + .012
    if y - .05 > -high / 2:                           # heater
        k.box((.196, .044, .006), (0, y - .024, .002), BLACK, bevel=.002)
        if shape == "square":                         # slides
            for i in range(2):
                yy = y - .015 - i * .017
                k.box((.120, .004, .002), (-.028, yy, .0055), BLACK.shade(.2), bevel=0, fine=2)
                k.box((.120, .0015, .001), (-.028, yy - .006, .0055), PAINT.of("a83a2c" if i else "d0d0cc"), bevel=0, fine=1)
                k.box((.008, .012, .012), (-.075 + k.r.uniform(0, .09), yy, .010), SATIN, bevel=.002, fine=2)
            knob_(k, (.066, y - .024, .005), .015)
        else:
            for i in range(3):
                knob_(k, (-.062 + i * .062, y - .024, .005), .017)
                for q in range(7):
                    t = math.radians(210 - q * 40)
                    k.box((.002, .002, .001), (-.062 + i * .062 + math.cos(t) * .021, y - .024 + math.sin(t) * .021, .0055), PAINT.of("5a8ac8" if q < 3 and i == 0 else "c84a3a" if q > 3 and i == 0 else "d8d8d2"), bevel=0, fine=1)
        y -= .056
    if y - .03 > -high / 2:
        for i in range(5):                            # switches, one with the red triangle
            k.box((.026, .017, .007), (-.064 + i * .032, y - .012, .003), BLACK.shade(1.5) if i != 2 else PAINT.of("a8241c"), bevel=.002, fine=2)
        y -= .032
    if y - .035 > -high / 2 and shape != "slope":     # ashtray and lighter
        k.box((.115, .032, .008), (-.025, y - .018, .003), B.shade(1.2), bevel=.003, fine=2)
        k.cyl(.011, .008, (.068, y - .018, .005), BLACK, (90, 0, 0), sides=14, bevel=.002, fine=2)
        k.cyl(.0135, .003, (.068, y - .018, .003), CHROME, (90, 0, 0), sides=16, bevel=.001, fine=1)
    k.pop()


def column(k, c, look):
    up, lever = look[0], look[8]
    A = PLASTIC.of(up).shade(.8)
    k.push(c.hub, (-math.degrees(c.tilt), 0, 0))
    long = .20
    k.loft([[(x * r, y * r + .0 - q * .06, -.045 - q * long) for x, y in ((-1, -.9), (-.5, -1.25), (.5, -1.25), (1, -.9), (1, .5), (.6, .95), (-.6, .95), (-1, .5))] for q, r in ((0, .034), (.35, .044), (1, .050))], A, fine=0)
    k.cyl(.030, .012, (0, 0, -.040), BLACK, (90, 0, 0), sides=20, bevel=.002, fine=2)
    for s in (-1, 1):                                 # the stalks
        if s > 0 and lever == "column":
            continue
        k.tube([(s * .034, .0, -.080), (s * .09, .010, -.072), (s * .135, .016, -.062)], [.0055, .0050, .0075], BLACK, 8)
        k.cyl(.0085, .022, (s * .142, .017, -.060), BLACK.shade(1.3), (0, 0, 90), sides=10, bevel=.002, fine=2)
        k.box((.016, .001, .003), (s * .115, .021, -.064), PAINT.of("d8d8d2"), bevel=0, fine=1)
    if lever == "column":
        k.tube([(.030, .02, -.085), (.075, .055, -.082), (.150, .075, -.060), (.178, .078, -.048)], .0065, CHROME, 8)
        k.ball(.014, (.186, .079, -.044), BLACK, 12, squash=(1.3, .8, .9))
        k.box((.005, .010, .004), (.196, .079, -.032), BLACK.shade(2), bevel=.001, fine=1)
    if lever == "paddle":
        for s in (-1, 1):
            k.cut([(s * .070, -.02), (s * .125, .0), (s * .118, .062), (s * .075, .040)][::s], .006, (0, 0, -.050), SATIN, bevel=.002)
    # The key, with what hangs from it.
    if lever not in ("dial", "paddle", "seq", "buttons"):
        k.push((.046, -.012, -.105), (0, 90, 0))
        k.cyl(.013, .008, (0, 0, .002), CHROME, (90, 0, 0), sides=14, bevel=.002, fine=2)
        k.box((.004, .024, .030), (0, 0, .020), BLACK, bevel=.002, fine=2)
        k.tube(k.arc(.012, 0, 330, 12, "yz", (0, -.016, .038)), .0012, CHROME, 5, close=True, fine=1)
        k.box((.003, .038, .020), (0, -.045, .038), LEATHER.of(k.r.choice(["7a3a22", "2a4a6a", "3a5a34"])), (0, 0, 5), bevel=.001, fine=1)
        k.pop()
    k.pop()


def pedals(k, c, look):
    x, y = c.me[0], c.floor
    z = c.cowl + max(.08, (c.E - c.cowl) * .3)
    z = min(z, c.hub[2] - .12)
    three = look[8] in ("stick", "seq")
    race = look[7] == "race"
    pad = PLASTIC.of("a8aaac", wear=.4) if race else RUBBER
    rows = [(.115, .040, .090, .0), (-.005 if three else -.02, .060 if three else .105, .046, .035)] + ([(-.115, .056, .048, .035)] if three else [])
    for px, pw, ph, out in rows:
        k.push((x + px, y + .115 + (.0 if ph > .06 else .03), z + out), (-28, 0, 0))
        k.box((pw, ph, .010), (0, 0, 0), pad, bevel=.003)
        for i in range(4):
            k.box((pw * .86, .0025, .003), (0, ph * (i - 1.5) * .22, .006), pad.shade(1.8), bevel=0, fine=1)
        k.tube([(0, .02, -.006), (0, .10, -.030), (0, .20, -.028)], .0065, CAST, 6)
        k.pop()
    k.box((.055, .15, .020), (-c.w + .05, y + .10, z + .02), RUBBER, (-30, 0, 0), bevel=.004, fine=2)


# -------------------------------------------------------------------------------------------------------------- the seats
def seat(k, x, y, z, wide, kind, mat, inner, rest=True, belt=0):
    inner = inner or mat.shade(1.0)
    sew = mat.shade(.6)
    n = 8
    if kind == "race":
        shell = PLASTIC.of("18191b")
        k.push((x, y, z))
        k.box((.40, .03, .44), (0, .07, -.09), CAST, bevel=.004, fine=2)
        for s in (-1, 1):
            k.soft((.075, .20, .47), (s * .215, .20, -.08), shell, (7, 0, 0), .15, .4, n=5)
        k.soft((.38, .09, .47), (0, .135, -.09), inner, (7, 0, 0), .2, .4, n=n)
        k.push((0, .16, .165), (15.5, 0, 0))
        k.soft((.47, .62, .060), (0, .29, .055), shell, puff=.1, round_=.45, n=6)
        k.soft((.36, .54, .055), (0, .30, .020), inner, puff=.2, round_=.45, n=n)
        for s in (-1, 1):
            k.soft((.070, .36, .13), (s * .205, .20, -.02), shell, (0, s * 12, 0), .2, .45, n=5)
            k.soft((.075, .19, .13), (s * .235, .50, -.01), shell, (0, s * 14, 0), .2, .45, n=5)
            k.soft((.060, .19, .15), (s * .150, .74, -.02), shell, (0, s * 10, 0), .2, .45, n=5)
        k.soft((.27, .24, .055), (0, .74, .03), inner, puff=.2, round_=.45, n=6)
        red = FABRIC.of("a01818")
        for s in (-1, 1):                             # the harness
            k.tube([(s * .070, .66, .05), (s * .075, .62, -.02), (s * .070, .40, -.030), (s * .055, .10, -.045), (s * .03, .0, -.10)], .024, red, 6, flat=.10)
            k.tube([(s * .22, .03, .0), (s * .14, .015, -.07), (s * .03, .0, -.11)], .022, red, 6, flat=.12, fine=2)
        k.cyl(.027, .014, (0, .005, -.115), CHROME, (70, 0, 0), sides=16, bevel=.003, fine=2)
        k.pop()
        k.pop()
        return
    big = wide > .75
    k.push((x, y, z))
    base = PLASTIC.of("1c1d1e")
    k.box((wide * .86, .07, .40), (0, .035, -.06), base, bevel=.008)
    for s in (-1, 1):
        k.box((.022, .022, .50), (s * wide * .34, .012, -.06), STEEL.shade(.5), bevel=.003, fine=2)
    side = 0 if big or kind in ("driver",) else .075 if kind == "sport" else .060 if kind == "bucket" else .040
    lift = {"sport": .035, "bucket": .016}.get(kind, .006)
    # Cushion.
    k.push((0, .125, -.10), (6.9, 0, 0))
    parts = 2 if big and kind == "lounge" else 1
    if big:
        parts = max(parts, 3 if wide > 1.1 else 2)
    span = wide - side * 2
    for i in range(parts):
        pw = span / parts
        k.soft((pw + .004, .135, .50), (-span / 2 + pw * (i + .5), 0, 0), inner, (0, 0, 0), .20, .38, n=n, sag=.008)
    if side:
        for s in (-1, 1):
            k.soft((side + .020, .135 + lift, .50), (s * (wide / 2 - side / 2), lift * .5, 0), mat, (0, 0, s * -6), .18, .45, n=6)
    if kind in ("lounge", "bench", "low", "captain"):  # stitched across
        for i in range(-3, 4):
            k.box((span * .92, .004, .004), (0, .0665 - abs(i) * .0009, i * .062), sew, bevel=0, fine=1)
    else:
        for i in range(-2, 3):
            k.box((.0035, .004, .36), (i * span * .17, .0665, 0), sew, bevel=0, fine=1)
    k.pop()
    # Back.
    tall = {"low": .52, "driver": .70}.get(kind, .60)
    k.push((0, .16, .165), (15.5, 0, 0))
    for i in range(parts):
        pw = span / parts
        k.soft((pw + .004, tall, .115), (-span / 2 + pw * (i + .5), tall / 2 - .01, 0), inner, puff=.18, round_=.42, n=n)
    if side:
        for s in (-1, 1):
            k.soft((side + .020, tall * .92, .125 + lift * 1.6), (s * (wide / 2 - side / 2), tall / 2 - .02, -lift * .8), mat, (0, s * 8, 0), .18, .45, n=6)
    k.soft((wide * .94, tall * .96, .05), (0, tall / 2 - .01, .045), mat.shade(.85), puff=.08, round_=.4, n=5, fine=2)
    if kind in ("lounge", "bench", "low", "captain"):
        for i in range(-3, 4):
            k.box((span * .90, .004, .004), (0, tall * .5 + i * .070, -.0565 + abs(i) * .0009), sew, bevel=0, fine=1)
    else:
        for i in range(-2, 3):
            k.box((.0035, tall * .62, .004), (i * span * .17, tall * .48, -.0565), sew, bevel=0, fine=1)
    if rest and kind != "low":
        spots = [0] if not big else [-wide * .3, wide * .3]
        for hx in spots:
            for s in (-1, 1):
                k.cyl(.006, .10, (hx + s * .055, tall + .03, .005), CHROME, sides=8, bevel=0, fine=2)
            k.soft((.255, .155, .085), (hx, tall + .115, .0), mat, puff=.22, round_=.45, n=6)
    if not big and kind not in ("bench",):            # a pocket behind, the lever at the side
        k.box((wide * .66, .22, .008), (0, .18, .072), mat.shade(.7), bevel=.003, fine=2)
        if k.r.random() < .6:
            k.pane(.16, .20, (.03, .22, .080), "map", (0, 180, 2), fine=1)
    k.pop()
    if belt:
        k.box((.030, .055, .016), (-belt * (wide / 2 + .012), .20, .10), BLACK, (10, 0, 0), bevel=.003, fine=2)
        k.box((.020, .010, .010), (-belt * (wide / 2 + .012), .229, .102), PAINT.of("b8241c"), bevel=.001, fine=1)
        k.tube([(belt * (wide / 2 + .035), .06, .16), (belt * (wide / 2 + .050), .40, .28), (belt * (wide / 2 + .045), .74, .38)], .023, FABRIC.of("26272a"), 6, flat=.10, fine=2)
        k.box((.006, .060, .045), (belt * (wide / 2 + .050), .44, .295), CHROME, bevel=.002, fine=1)
    k.pop()


def seats(k, c, look):
    mat = look[2].of(look[3])
    inner = look[2].of(look[4]) if look[4] else None
    kind = look[7]
    y = c.floor
    x, _, z = c.me
    if c.bench:
        seat(k, 0, y, z, c.w * 1.75, "bench" if kind != "captain" else kind, mat, inner, c.shape["height"] - c.floor > 1.05) if kind == "bench" else [seat(k, s * x, y, z, .50, kind, mat, inner, True, -s) for s in (1, -1)]
    elif kind == "driver":
        seat(k, x, y + .02, z, .50, kind, mat, inner, True, -1)
        k.cyl(.11, .05, (x, y + .03, z - .05), CAST, sides=16)
    else:
        for s in (1, -1):
            seat(k, s * x, y, z, .50, kind if kind != "captain" else "captain", mat, inner, True, -s)
    if kind == "captain":
        for s in (1, -1):
            k.soft((.055, .05, .30), (s * x - s * -.285, y + .37, z + .05), mat, (4, 0, 0), .2, .45, n=5)
    if c.back_row is not None:
        t = (c.back_row + .42 - c.roof[1]) / max(c.shape["deck"][0] - c.roof[1], .01)
        over = c.high + (c.shape["deck"][1] - c.high) * min(max(t, 0), 1)
        seat(k, 0, y, c.back_row, c.w * 1.75, "lounge" if kind in ("lounge", "captain") else "back", mat, inner, over > y + 1.0)


def console(k, c, look):
    up, low, lever = look[0], look[1], look[8]
    y, mz = c.floor, c.me[2]
    A, B = PLASTIC.of(low), PLASTIC.of(up)
    front = c.cowl + .05
    CAR = CARPET.of("232324") if up not in ("c9c4ba",) else CARPET.of("6a665e")
    end = c.rear - .02 if c.back_row is None else min(c.back_row + .62, c.rear - .02)
    if lever == "buttons":
        end = mz + .5
    # Carpet, the hump the gearbox lies under, mats.
    k.box((c.w * 1.98, .008, end - front), (0, y + .005, (front + end) / 2), CAR if look[7] not in ("race", "driver") else RUBBER if look[7] == "driver" else PAINT.of("c8c8c4"), bevel=0)
    if lever not in ("dial", "buttons"):
        k.loft([[(-.13, y, zz), (-.10, y + h * .8, zz), (-.05, y + h, zz), (.05, y + h, zz), (.10, y + h * .8, zz), (.13, y, zz)] for zz, h in ((front, .16), (c.E, .13), (mz, .10), (min(mz + .75, end), .08))], CAR.shade(.9) if look[7] != "race" else PAINT.of("b8b8b4"))
    for s in (-1, 1):
        zz = c.E + (mz - .34 - c.E) / 2
        k.box((.40, .010, max(mz - .30 - c.E + .10, .2)), (s * -c.me[0], y + .014, zz), RUBBER.shade(1.2), bevel=.003, fine=2)
        for i in range(5):
            k.box((.34, .004, .010), (s * -c.me[0], y + .021, zz - .12 + i * .05), RUBBER.shade(.8), bevel=0, fine=1)
    if c.bench or lever in ("buttons",) or look[7] in ("lounge", "captain"):
        return
    # Between the seats.
    a, b = c.E + .02, mz + .36
    if look[7] == "race":
        b = mz - .2
    h = .20
    if lever == "dial":                               # it floats
        k.box((.21, .035, b - a), (0, y + .30, (a + b) / 2), PLASTIC.of(up), bevel=.012)
        k.box((.19, .16, .05), (0, y + .20, b - .05), A, bevel=.01)
        top = y + .3175
    else:
        along(k, [(a, y), (a, y + .27), (a + .07, y + .235), (mz - .22, y + h), (b, y + h), (b + .01, y + h - .02), (b + .01, y)], .195, 0, A, .008)
        top = y + h
    lz = mz - .36
    ty = y + .235 - .035 * min(max((lz - a - .07) / max(mz - .22 - a - .07, .05), 0), 1) if lever != "dial" else top
    knob = (0, y + .39, mz - .375)
    if lever in ("stick", "seq", "pistol"):
        k.box((.105, .005, .125), (0, ty + .001, lz), BLACK if look[6] != "wood" else WOOD.of("5a3018"), (5, 0, 0), bevel=.002, fine=2)
        if look[7] != "race":
            boot = LEATHER.of("1a1a1b")
            k.loft([[(math.cos(math.tau * i / 10) * r * (1.05 if i % 2 else .92), ty + q, lz + math.sin(math.tau * i / 10) * r * 1.15 * (1.05 if i % 2 else .92)) for i in range(10)][::-1] for q, r in ((.002, .044), (.022, .036), (.045, .021), (.066, .011))], boot)
        k.tube([(0, ty, lz + .010), (0, ty + .07, lz), knob], .0062 if lever != "seq" else .009, CHROME, 8)
        if lever == "pistol":
            k.cut([(-.022, -.03), (.012, -.03), (.014, .02), (.034, .045), (.028, .066), (-.016, .058), (-.026, .02)], .026, (0, knob[1] + .005, knob[2]), WOOD.of("6a3a1c"), (0, 90, 0), bevel=.006)
        elif lever == "seq":
            k.cyl(.017, .085, knob, Mat("chrome", "2a4a9a"), sides=16, bevel=.004)
        else:
            k.ball(.0235, (0, knob[1] + .003, knob[2]), LEATHER.of("1c1c1d") if look[5] != "square" else BLACK, 14, squash=(1, 1.08, 1))
            k.cyl(.013, .002, (0, knob[1] + .027, knob[2]), SATIN, sides=14, bevel=0, fine=2)
            for g in range(3):                        # the pattern
                k.box((.0012, .0008, .013), ((g - 1) * .0065, knob[1] + .0285, knob[2]), BLACK, bevel=0, fine=1)
            k.box((.0142, .0008, .0012), (0, knob[1] + .0285, knob[2]), BLACK, bevel=0, fine=1)
    elif lever in ("auto", "paddle"):
        k.box((.085, .006, .150), (0, ty + .002, lz + .01), BLACK, (6, 0, 0), bevel=.002)
        k.box((.012, .003, .110), (.0, ty + .006, lz + .01), BLACK.shade(.2), (6, 0, 0), bevel=0, fine=2)
        for i, g in enumerate("PRND"):
            k.text(g, .010, (-.028, ty + .0075 - i * .0022 + .003, lz - .035 + i * .022), glow("d8e8ff" if g != "D" else "ffb040", .8), (-84, 0, 0), font=SANS, depth=0, fine=1)
        k.tube([(0, ty, lz + .01), (0, y + .36, lz - .005)], .008, CHROME, 8)
        k.soft((.040, .075, .052), (0, y + .385, lz - .010), LEATHER.of("1c1c1d"), (10, 0, 0), .3, .45, n=6)
        k.box((.018, .003, .024), (0, y + .423, lz - .012), SATIN, (10, 0, 0), bevel=.001, fine=1)
    else:                                             # a dial to turn
        k.cyl(.030, .018, (0, top + .009, lz + .08), SATIN, sides=28, bevel=.003)
        k.cyl(.022, .001, (0, top + .0185, lz + .08), BLACK, sides=20, bevel=0, fine=2)
        k.text("D", .012, (0, top + .020, lz + .08), glow("8ae0ff", 1.0), (-90, 0, 0), font=SANS, depth=0, fine=1)
    if look[7] == "race":
        k.tube([(.10, y + .06, mz - .10), (.10, y + .32, mz - .30)], .011, Mat("paint", "b8241c"), 8)      # hydraulic handbrake
        k.cyl(.016, .11, (.10, y + .35, mz - .323), GRIP, (-38, 0, 0), sides=12, bevel=.003)
        return
    # Cups, coins, the handbrake, a lid to lean on.
    cz = mz - .20
    for s in (-1, 1):
        k.lathe([(.040, .003), (.036, .004), (.034, -.002), (.033, -.030), (0, -.030)], (s * .044, top + .001, cz), BLACK, sides=20, fine=2)
        k.cyl(.034, .001, (s * .044, top + .002, cz), BLACK.shade(.3), sides=20, bevel=0, fine=2)
    if lever in ("stick", "pistol", "auto"):
        k.box((.030, .010, .12), (.045, top + .003, mz - .02), BLACK, bevel=.003, fine=2)
        k.tube([(.045, top + .005, mz + .06), (.045, top + .035, mz - .02), (.045, top + .050, mz - .06)], .008, BLACK, 8)
        k.cyl(.0155, .10, (.045, top + .066, mz - .115), LEATHER.of("1c1c1d"), (-73, 0, 0), sides=12, bevel=.004)
        k.cyl(.007, .012, (.045, top + .083, mz - .170), CHROME, (-73, 0, 0), sides=10, bevel=.002, fine=1)
    k.soft((.19, .060, .24), (0, top + .030, mz + .235), look[2].of(look[3]), (0, 0, 0), .15, .4, n=6)
    k.box((.05, .010, .012), (0, top + .018, mz + .110), BLACK, bevel=.002, fine=1)


def overhead(k, c, look):
    top = c.high - .085
    z = c.roof[0] + .10
    x = min(-c.me[0], .40)
    lining = FABRIC.of("b8b2a6" if look[0] not in ("161617", "17181a", "1c1c1d") else "2a2a2c")
    if look[7] != "race":
        for s in (-1, 1):
            k.soft((.32, .018, .135), (s * x * .92, top, z), lining, (-9, 0, 0), .1, .45, n=5, fine=2)
        k.box((.10, .016, .055), (0, top + .012, z + .02), lining.shade(.8), bevel=.004, fine=2)
        k.box((.05, .004, .032), (0, top + .003, z + .02), glow("fff0d0", .25), bevel=.001, fine=2)
    if c.shape.get("bed") is None and c.back_row and look[5] != "slope":     # handles over the doors
        for s in (-1, 1):
            q = s * min(c.half * .66, .60)
            k.tube([(q, top - .004, c.me[2] + .02), (q, top - .036, c.me[2] + .04), (q, top - .036, c.me[2] + .16), (q, top - .004, c.me[2] + .18)], .007, lining.shade(.7), 6, fine=2)


# ------------------------------------------------------------------------------------------------- what was left lying about
def clutter(k, c, look):
    y, T, E = c.floor, c.T, c.E
    x, _, z = c.me
    px = -x
    on = y + .215                                     # on the passenger's cushion
    has_console = not (c.bench or look[8] == "buttons" or look[7] in ("lounge", "captain", "race"))
    cup_at = (-.044, y + .200, z - .20) if has_console else (px * .55, y + .008, z - .42)
    hang = (0, c.high - .17, c.roof[0] + .045)
    for what in look[12]:
        if what == "cup":
            p = cup_at
            k.lathe([(.026, 0), (.036, .098), (.037, .100)], p, PAPER, sides=18, print_band=None, fine=2)
            k.lathe([(.0385, .096), (.039, .102), (.035, .108), (.034, .114), (0, .114)], p, PLASTIC.of("2a2a2b"), sides=18, fine=2)
            k.lathe([(.0305, .034), (.0345, .072)], p, CARD.of("9a7448"), sides=18, fine=2)
        elif what == "bottle":
            p = (.044, y + (.200 if has_console else .02), z - .20)
            k.lathe([(.030, 0), (.031, .010), (.030, .10), (.031, .13), (.013, .172), (.013, .180)], p, GLASS, sides=16, fine=2)
            k.cyl(.0145, .016, (p[0], p[1] + .186, p[2]), PLASTIC.of("2a6ab0"), sides=12, bevel=.002, fine=2)
        elif what == "phone":
            k.push((.0, y + (.262 if look[8] != "dial" else .325), z + .235 if look[8] != "dial" else z - .1), (0, 12, 0))
            k.box((.074, .008, .15), (0, .006, 0), BLACK, bevel=.003, fine=2)
            k.pane(.066, .138, (0, .0106, 0), "phone_map", (-90, 0, 0), shine=.6, fine=2)
            k.pop()
        elif what == "tissues":
            k.box((.23, .055, .12), (px * .1, T + .030, E - .10) if E - c.cowl > .24 else (0, y + .46 + .15, (c.back_row or z) + .55), PAINT.of("6a8ab0"), (0, 6, 0), bevel=.002, fine=2)
        elif what == "fir":                           # smells of cedar
            k.tube([(0, hang[1] + .055, hang[2]), (0, hang[1], hang[2])], .0008, PAPER, 4, fine=1)
            pts = [(0, 0), (.020, -.030), (.012, -.030), (.030, -.062), (.006, -.062), (.006, -.076), (-.006, -.076), (-.006, -.062), (-.030, -.062), (-.012, -.030), (-.020, -.030)]
            k.cut(pts[::-1], .002, hang, PAINT.of("3a7a3a"), (0, 24, 0), fine=2)
        elif what == "fish":
            k.tube([(0, hang[1] + .055, hang[2]), (0, hang[1], hang[2])], .0008, PAPER, 4, fine=1)
            from .signs import fish
            k.cut([(p_[0], p_[1]) for p_ in fish(0, 0, .08)], .003, (0, hang[1] - .016, hang[2]), PAINT.of("d86a3a"), (0, 18, 0), fine=2)
        elif what == "dice":
            for s in (-1, 1):
                k.tube([(0, hang[1] + .055, hang[2]), (s * .024, hang[1] - .03 - s * .012, hang[2])], .0012, PAPER, 4, fine=1)
                k.push((s * .026, hang[1] - .055 - s * .012, hang[2]), (12, s * 28, 8 * s))
                k.box((.042, .042, .042), (0, 0, 0), FABRIC.of("a81c1c"), bevel=.006, fine=2)
                for u, v in ((-1, -1), (1, 1), (0, 0), (-1, 1), (1, -1)):
                    k.cyl(.0035, .001, (u * .011, v * .011, .0212), WHITE, (90, 0, 0), sides=8, bevel=0, fine=1)
                k.pop()
        elif what == "receipts":
            for i in range(3):
                k.pane(.055, .12, (px + k.r.uniform(-.12, .12), y + .024 + i * .001, z - .46 + k.r.uniform(-.05, .08)), "receipt", (-90, k.r.uniform(0, 180), 0), fine=1)
        elif what == "map":
            k.push((px + .02, on, z - .12), (6.9, 14, 0))
            k.box((.13, .006, .22), (0, .003, 0), PAPER, bevel=.001, fine=2)
            k.pane(.128, .218, (0, .0066, 0), "map", (-90, 0, 0), fine=2)
            k.pop()
        elif what == "clipboard":
            k.push((px * (1 if not c.bench else .8), on + .004, z - .10), (6.9, -16, 0))
            k.box((.23, .004, .32), (0, .002, 0), WOOD.of("6a4a2c"), bevel=.001, fine=2)
            k.pane(.205, .27, (0, .0052, .012), "notes" if has("notes") else "receipt", (-90, 0, 0), fine=2)
            k.box((.09, .012, .024), (0, .008, -.142), CHROME, bevel=.003, fine=2)
            k.tube([(.07, .010, -.06), (.085, .010, .07)], .0035, PLASTIC.of("2a4a9a"), 6, fine=1)
            k.pop()
        elif what == "gloves":
            for i in range(2):
                k.push((px * .5 + i * .05, T + .004, E - .09), (-90, 40 + i * 50, 0)) if E - c.cowl > .26 else k.push((px + .1 + i * .05, on + .002, z - .02 - i * .05), (-84, 30 + i * 50, 0))
                k.soft((.085, .11, .026), (0, 0, .012), LEATHER.of("b08a50"), puff=.2, round_=.45, n=5, fine=2)
                for f in range(4):
                    k.soft((.020, .070, .020), (-.031 + f * .0205, .080, .010), LEATHER.of("b08a50"), (0, 0, 4 - f * 3), .2, .5, n=3, fine=2)
                k.pop()
        elif what == "tapes":
            for i in range(3):
                k.push((px + i * .035 - .04, on + .003 + i * .011, z - .13 + i * .02), (6.9, 20 + i * 32, 0))
                k.box((.100, .010, .063), (0, .005, 0), PLASTIC.of(["d8d4c8", "2a2a2c", "a83a2c"][i]), bevel=.001, fine=2)
                k.box((.080, .0008, .030), (0, .0103, -.008), PAPER.of(["d86a3a", "e8c84a", "efeadc"][i]), bevel=0, fine=1)
                k.pop()
        elif what == "hat":
            k.push((px * .8, on + .005, z + .02), (4, 30, 0))
            k.lathe([(.150, 0), (.132, .006), (.122, .04), (.105, .095), (.060, .130), (0, .138)], (0, 0, 0), PLASTIC.of("e8b820"), sides=24, fine=2, squash=(.86, 1))
            k.box((.020, .006, .20), (0, .134, 0), PLASTIC.of("e8b820"), bevel=.002, fine=1)
            k.pop()
        elif what == "gauges":                        # boost, oil, volts on top of the dash
            for i in range(3):
                k.push((-.062 + i * .062, T + .030, E - .05), (-10, 0, 0))
                k.cyl(.030, .045, (0, 0, -.020), BLACK, (90, 0, 0), sides=22, bevel=.004)
                k.cyl(.026, .001, (0, 0, .0032), PAINT.of("e8e8e2"), (90, 0, 0), sides=20, bevel=0, fine=2)
                for q in range(9):
                    t = math.radians(225 - q * 33.75)
                    k.box((.0015, .005, .0006), (math.cos(t) * .022, math.sin(t) * .022, .0040), BLACK if q < 7 else PAINT.of("c8241c"), (0, 0, math.degrees(t) - 90), bevel=0, fine=1)
                k.box((.0018, .021, .0008), (-.006, .004, .0046), PAINT.of("d83a1c"), (0, 0, 48 + i * 14), bevel=0, fine=1)
                k.pop()
        elif what == "boxes":
            for i in range(4):
                s = k.r.uniform(.24, .40)
                k.box((s, s * .8, s * .9), (k.r.uniform(-.55, .55), y + s * .4 + .01, min(c.back_row + .75 + i * .22, c.rear - .3)), CARD, (0, k.r.uniform(-25, 25), 0), bevel=.003)
        elif what == "beacon":
            k.box((.12, .035, .07), (.02, T + .020, E - .10), BLACK, bevel=.004, fine=2)
            for i in range(4):
                k.box((.014, .014, .006), (-.022 + i * .026, T + .022, E - .063), glow(["ffa020", "ffa020", "40ff60", "ff3020"][i], .6 if i < 2 else .1), bevel=.001, fine=1)
        elif what == "police":
            police(k, c)
        elif what == "rally":
            rally(k, c)
        elif what == "medic":
            medic(k, c)
        elif what == "bus":
            bus(k, c)
        elif what in EXTRA:
            EXTRA[what](k, c)


def handset(k, at, turn=(0, 0, 0)):
    """A two way radio with its microphone on a curly cord."""
    k.push(at, turn)
    k.box((.17, .050, .12), (0, 0, -.06), BLACK, bevel=.004)
    k.box((.062, .020, .002), (-.030, .006, .0015), glow("ff9a30", .5), bevel=0, fine=2)
    k.text("TAC 2", .011, (-.030, .006, .003), BLACK, font=SANS, depth=0, fine=1)
    knob_(k, (.055, .004, .001), .011)
    for i in range(5):
        k.box((.012, .007, .003), (-.056 + i * .017, -.016, .0015), BLACK.shade(2), bevel=.001, fine=1)
    k.soft((.052, .072, .030), (.115, -.005, .010), BLACK, puff=.2, round_=.4, n=5)
    cord = [(.115 - .10 * t + math.cos(t * 75) * .006, -.045 - .11 * math.sin(t * math.pi) + .02 * t, .012 + math.sin(t * 75) * .006) for t in [i / 72 for i in range(73)]]
    k.tube(cord, .0022, BLACK, 5, fine=1)
    k.pop()


def police(k, c):
    y, z = c.floor, c.me[2]
    handset(k, (0, y + .30, c.E + .085), (-28, 0, 0))
    k.box((.20, .24, .34), (0, y + .12, c.E + .22), CAST, bevel=.006)
    for i in range(6):                                # sirens and lamps
        k.box((.022, .012, .016), (-.065 + i * .026, y + .246, c.E + .16), [PAINT.of("a8241c"), PAINT.of("2448b0"), WHITE][i % 3], bevel=.002, fine=2)
    # The computer on its arm.
    k.tube([(.05, y + .20, c.E + .32), (.07, y + .42, c.E + .32)], .016, CAST, 10)
    k.push((.08, y + .44, c.E + .33), (0, -24, 0))
    k.box((.31, .024, .23), (0, .012, 0), PLASTIC.of("2a2c2e"), bevel=.004)
    for r in range(4):
        for q in range(12):
            k.box((.018, .003, .015), (-.121 + q * .022, .0255, -.075 + r * .020), BLACK, bevel=.0008, fine=1)
    k.box((.07, .002, .04), (0, .0250, .060), BLACK.shade(1.8), bevel=0, fine=1)
    k.push((0, .022, -.112), (-14, 0, 0))
    k.box((.31, .215, .014), (0, .108, 0), PLASTIC.of("2a2c2e"), bevel=.004)
    k.pane(.275, .180, (0, .110, .0076), "gps_screen", shine=.8)
    k.pop()
    k.pop()
    # A shotgun upright, the cage behind.
    k.box((.07, .05, .06), (.0, y + .30, z + .02), CAST, bevel=.004)
    zc = z + .50
    w = c.w * .94
    top = c.high - .10
    k.box((w * 2, .46, .012), (0, y + .30, zc), STEEL.of("2c2e30"), bevel=.002)
    wt = w * .82
    k.tube([(-w, y + .52, zc), (-wt, top, zc), (wt, top, zc), (w, y + .52, zc)], .015, CAST, 8)
    k.tube([(-w, y + .54, zc), (w, y + .54, zc)], .014, CAST, 8)
    many = 22 if k.lod == 0 else 11
    for i in range(1, many):
        xx = -w + 2 * w * i / many
        hi = top if abs(xx) < wt else y + .52 + (top - y - .52) * (w - abs(xx)) / (w - wt)
        k.tube([(xx, y + .54, zc), (xx, hi, zc)], .0028, STEEL, 4, fine=2)
    for i in range(1, 9):
        yy = y + .54 + (top - y - .54) * i / 9
        ww = w - (w - wt) * i / 9
        k.tube([(-ww, yy, zc), (ww, yy, zc)], .0028, STEEL, 4, fine=1)


def rally(k, c):
    """Cage, extinguisher, net of notes, nothing else."""
    y = c.floor
    bar = PAINT.of("d8d8d4")
    w = c.w * .93
    top = c.high - .075
    wt = c.half * .66
    zb, zf = c.me[2] + .50, c.roof[0] + .04
    for zz in (zb,):
        k.tube([(-w, y, zz), (-w, y + .55, zz), (-wt, top, zz), (wt, top, zz), (w, y + .55, zz), (w, y, zz)], .021, bar, 10)
    for s in (-1, 1):
        k.tube([(s * wt, top, zb), (s * wt, top, zf), (s * w * .97, c.T - .02, c.cowl + .05), (s * w * .97, y, c.cowl + .10)], .021, bar, 10)
        k.tube([(s * w * .98, y + .12, c.cowl + .12), (s * w * .98, y + .42, zb)], .019, bar, 8)
        k.tube([(s * w * .98, y + .40, c.cowl + .12), (s * w * .98, y + .14, zb)], .019, bar, 8)
        k.tube([(s * wt, top, zb), (s * w * .8, y + .20, c.rear - .05)], .021, bar, 10)
        k.cyl(.030, .30, (s * wt * .5 * 2, top - .002, zb - .25), FOAM.of("28282a"), (90, 0, 0), sides=12, bevel=.004)
    k.tube([(-w, y + .10, zb), (wt, top, zb)], .019, bar, 8)
    k.tube([(-wt, top, zf), (wt, top, zf)], .021, bar, 10)
    k.cyl(.052, .32, (-c.me[0] + .02, y + .075, c.me[2] - .42), PAINT.of("b01c18"), (0, 0, 90), sides=18, bevel=.014)
    k.cyl(.016, .05, (-c.me[0] + .20, y + .075, c.me[2] - .42), CHROME, (0, 0, 90), sides=10, fine=2)
    for q in (-.08, .10):
        k.tube(k.arc(.054, 0, 360, 14, "yz", (-c.me[0] + q, y + .075, c.me[2] - .42)), .004, STEEL, 4, close=True, fine=2)
    # Switches and a fire pull in the middle, an odometer in front of the co-driver.
    k.push((0, c.T - .19, c.E + .029), (-8, 0, 0))
    k.box((.24, .12, .004), (0, 0, .001), PLASTIC.of("8a8c8e"), bevel=.001)
    for i in range(6):
        k.cyl(.007, .004, (-.09 + i * .036, .024, .004), CHROME, (90, 0, 0), sides=10, bevel=0, fine=1)
        k.tube([(-.09 + i * .036, .024, .004), (-.09 + i * .036, .032 if i % 2 else .016, .022)], .003, CHROME, 6, fine=2)
        k.box((.022, .006, .001), (-.09 + i * .036, .046, .0036), PAINT.of("e8c030"), bevel=0, fine=1)
    k.cyl(.016, .012, (-.075, -.030, .008), PAINT.of("c01c18"), (90, 0, 0), sides=16, bevel=.003, fine=2)
    k.cyl(.012, .008, (.075, -.030, .006), PAINT.of("2a9a3a"), (90, 0, 0), sides=16, bevel=.002, fine=2)
    k.text("START", .008, (.040, -.030, .004), BLACK, font=SANS, depth=0, fine=1)
    k.pop()
    k.push((-c.me[0], c.T - .02, c.E + .025), (-15, 0, 0))
    k.box((.15, .060, .050), (0, 0, -.02), BLACK, bevel=.004)
    k.box((.110, .026, .002), (0, .004, .006), glow("ff5030", .3), bevel=0, fine=2)
    k.text("0247.6", .018, (0, .004, .0076), glow("ffd0b0", 1.4), font=SANS, depth=0, fine=2)
    k.pop()


def medic(k, c):
    y, w = c.floor, c.w * .95
    a, b = c.me[2] + .72, c.rear - .06
    white = PAINT.of("dcdeda")
    k.box((w * 2, .012, b - a), (0, y + .012, (a + b) / 2), RUBBER.of("5a6064"), bevel=0)
    # Cupboards on the left, a bench on the right, the stretcher between.
    k.box((.34, .52, b - a - .05), (-w + .17, y + .27, (a + b) / 2), white, bevel=.006)
    many = 4
    for i in range(many):
        zz = a + (b - a) * (i + .5) / many
        k.box((.008, .22, (b - a) / many - .03), (-w + .344, y + .38, zz), white.shade(.86), bevel=.003, fine=2)
        k.box((.012, .015, .07), (-w + .352, y + .47, zz), CHROME, bevel=.003, fine=2)
        k.box((.05, .09, .10), (-w + .10 + (i % 2) * .08, y + .575, zz), [PAINT.of("c83a2a"), PAINT.of("e8e8e2"), PAINT.of("3a78b0"), PAINT.of("e8a030")][i], bevel=.004, fine=2)
    k.box((.30, .24, b - a - .05), (w - .15, y + .13, (a + b) / 2), white, bevel=.006)
    k.soft((.31, .08, b - a - .05), (w - .15, y + .29, (a + b) / 2), VINYL.of("2a4a6a"), puff=.1, round_=.4, n=6)
    L = min(b - a - .10, 1.85)
    zc = (a + b) / 2
    for s in (-1, 1):
        k.tube([(s * .24, y + .33, zc - L / 2), (s * .24, y + .33, zc + L / 2)], .013, Mat("paint", "e0b020"), 8)
        for e in (-1, 1):
            k.tube([(s * .24, y + .33, zc + e * L * .1), (s * .24, y + .06, zc + e * L * .42)], .011, STEEL, 8)
            k.cyl(.042, .022, (s * .24, y + .055, zc + e * L * .42), RUBBER, (0, 0, 90), sides=14, bevel=.004)
        k.tube([(s * .27, y + .36, zc - .30), (s * .27, y + .50, zc - .28), (s * .27, y + .50, zc + .28), (s * .27, y + .36, zc + .30)], .008, CHROME, 6, fine=2)
    k.soft((.50, .085, L * .68), (0, y + .385, zc + L * .16), VINYL.of("3a3c40"), puff=.1, round_=.4, n=7)
    k.soft((.50, .085, L * .34), (0, y + .435, zc - L * .33), VINYL.of("3a3c40"), (20, 0, 0), .1, .4, n=6)
    k.soft((.40, .09, .24), (0, y + .555, zc - L * .40), FABRIC.of("e8e8e4"), (20, 0, 0), .3, .45, n=6)
    k.soft((.51, .035, L * .46), (0, y + .435, zc + L * .22), KNIT_BLUE, puff=.1, round_=.5, rough=.004, n=8)
    for q in (-.05, .30):
        k.box((.53, .006, .045), (0, y + .456 if q > 0 else y + .435, zc + q * L), FABRIC.of("c87820"), bevel=.001, fine=2)
    k.cyl(.055, .50, (-w + .42, y + .27, a + .05), PAINT.of("2a8a4a"), sides=16, bevel=.02)
    # Drip bag on a hook.
    k.tube([(.30, c.high - .10, zc), (.30, c.high - .16, zc)], .004, CHROME, 5, fine=2)
    k.soft((.10, .15, .030), (.30, c.high - .24, zc), GLASS, puff=.2, round_=.45, n=4)


KNIT_BLUE = FABRIC.of("4a6a8a")


def bus(k, c):
    y, w = c.floor, c.w * .97
    a, b = c.me[2] + .55, c.rear - .10
    top = c.high - .16
    k.box((w * 2, .010, b - a + .4), (0, y + .010, (a + b) / 2), RUBBER.of("44484c"), bevel=0)
    k.box((.03, .010, b - a), (.42, y + .014, (a + b) / 2), PAINT.of("d8b020"), bevel=0, fine=2)
    k.box((.03, .010, b - a), (-.42, y + .014, (a + b) / 2), PAINT.of("d8b020"), bevel=0, fine=2)
    cloth = FABRIC.of("2c4a6a")
    shell = PLASTIC.of("5a6066")
    z = a + .35
    i = 0
    while z < b - .3:
        for s in (-1, 1):
            for q in (0, 1):
                x = s * (w - .24 - q * .44)
                k.box((.42, .05, .42), (x, y + .42, z), shell, (4, 0, 0), bevel=.012)
                k.box((.42, .62, .045), (x, y + .72, z + .23), shell, (10, 0, 0), bevel=.012)
                k.soft((.38, .05, .38), (x, y + .455, z - .01), cloth, (4, 0, 0), .15, .4, n=4, fine=2)
                k.soft((.37, .50, .04), (x, y + .75, z + .205), cloth, (10, 0, 0), .15, .4, n=4, fine=2)
            k.tube([(s * (w - .46), y, z + .05), (s * (w - .46), y + .41, z + .05)], .022, STEEL, 8, fine=2)
            k.tube([(s * (w - .88), y + .90, z + .27), (s * (w - .88), y + 1.06, z + .31), (s * (w - .70), y + 1.07, z + .31)], .012, PAINT.of("e0b020"), 7, fine=2)
        if i % 2 == 0:
            for s in (-1, 1):
                k.tube([(s * (w - .90), y + .45, z + .28), (s * (w - .90), top, z + .28)], .016, CHROME, 8)
        z += .76
        i += 1
    for s in (-1, 1):
        k.tube([(s * .36, top - .06, a), (s * .36, top - .06, b)], .015, CHROME, 8)
        q = a + .3
        while q < b:
            k.tube([(s * .36, top - .07, q), (s * .36, top - .17, q)], .010, GRIP, 5, fine=2, flat=.25)
            k.tube(k.arc(.045, 0, 360, 12, "yz", (s * .36, top - .215, q)), .007, GRIP, 6, close=True, fine=2)
            q += .55
    # Behind the driver a wall, beside them the box for the fare.
    k.box((.74, 1.2, .025), (c.me[0] - .02, y + .62, c.me[2] + .52), PLASTIC.of("4a5056"), bevel=.006)
    k.push((c.me[0] + .66, y, c.me[2] - .30))
    k.box((.22, .82, .24), (0, .41, 0), STEEL.of("7a7e82"), bevel=.010)
    k.box((.20, .20, .20), (0, .92, 0), PLASTIC.of("23262a"), bevel=.012)
    k.box((.15, .10, .004), (0, .94, .102), glow("40d0ff", .5), bevel=0)
    k.text("EXACT FARE", .018, (0, .955, .1055), WHITE, font=SANS, depth=0, fine=1)
    k.text("$2.25", .032, (0, .92, .1055), WHITE, font=SANS, depth=0, fine=1)
    k.box((.10, .006, .025), (0, 1.022, -.02), BLACK.shade(.2), bevel=0, fine=2)
    k.pop()
    # Buttons for the doors, and what gear it's in.
    k.push((c.me[0] - .30 if c.me[0] - .30 > -w + .06 else -w + .08, c.T - .10, c.E + .10), (-60, 0, 0))
    k.box((.11, .20, .03), (0, 0, 0), BLACK, bevel=.005)
    for i, (t, col) in enumerate((("R", "d8d8d2"), ("N", "40d060"), ("D", "d8d8d2"))):
        k.box((.05, .035, .010), (0, .055 - i * .048, .018), BLACK.shade(1.8), bevel=.003, fine=2)
        k.text(t, .020, (0, .055 - i * .048, .0242), glow(col, .8), font=SANS, depth=0, fine=1)
    k.pop()


def wall(k, c, z, mat, window, bars=0, glass=None):
    """What parts the front from the back: a panel up to the window, a frame along the roof, something in it one sees through."""
    y, w, top = c.floor, c.w * .94, c.high - .10
    wt = w * (.82 if not c.shape.get("boxy") else .96)
    k.cut([(-w, y + .06), (w, y + .06), (w, window), (-w, window)], .016, (0, 0, z), mat, bevel=.002)
    k.tube([(-w, window, z), (-wt, top, z), (wt, top, z), (w, window, z)], .014, CAST, 8)
    k.tube([(-w, window, z), (w, window, z)], .013, CAST, 8)
    if glass:
        k.cut([(-w + .01, window), (w - .01, window), (wt - .01, top), (-wt + .01, top)], .006, (0, 0, z), glass, bevel=0)
    for i in range(1, bars):
        q = -1 + 2 * i / bars
        k.tube([(w * q, window, z), (wt * q, top, z)], .006, STEEL, 5, fine=0 if i % 2 == 0 else 1)
    return w, wt, top


def taxi(k, c):
    """A meter that runs, a wall with a slot for the money, whose cab it is, a sticker about shoes."""
    y, z = c.floor, c.me[2]
    k.push((.02, c.T + .035, c.E - .05), (-12, 0, 0))
    k.box((.19, .075, .09), (0, 0, -.03), BLACK, bevel=.006)
    k.box((.150, .034, .002), (0, .008, .016), PLASTIC.of("200806"), bevel=0, fine=2)
    k.text("3.50", .024, (.028, .008, .0175), glow("ff3a20", 1.4), font=SANS, depth=0, fine=2)
    k.text("FARE", .008, (-.050, .008, .0175), glow("ff3a20", .8), font=SANS, depth=0, fine=1)
    for i in range(4):
        k.box((.020, .009, .004), (-.054 + i * .036, -.024, .016), [PLASTIC.of("2a8a4a"), WHITE, WHITE, PLASTIC.of("b8281c")][i], bevel=.001, fine=1)
    k.pop()
    handset(k, (.02, y + .33, c.E + .075), (-24, 0, 0))
    zw = z + .50
    w, wt, top = wall(k, c, zw, VINYL.of("26272a"), y + .62, 0, GLASS)
    k.box((.24, .10, .05), (0, y + .66, zw), STEEL, bevel=.006)
    k.box((.19, .035, .056), (0, y + .67, zw), BLACK, bevel=.002, fine=2)
    k.text("PAY HERE", .014, (0, y + .632, zw + .0265), BLACK, font=SANS, depth=0, fine=1)
    # Towards the back seat: the license, the rates.
    for i, (x, wide, high, m) in enumerate(((-.30, .13, .17, WHITE), (.32, .17, .21, PAINT.of("f0c21c")))):
        k.box((wide, high, .004), (x, y + .80, zw + .008), m, bevel=.001)
        if i == 0:
            k.box((.055, .065, .001), (x - .028, y + .835, zw + .0106), PAINT.of("6a7a8a"), bevel=0, fine=1)
            k.cyl(.016, .001, (x - .028, y + .842, zw + .0116), PAINT.of("8a6248"), (90, 0, 0), sides=10, bevel=0, fine=1)
            for q in range(4):
                k.box((.10 - q * .012, .006, .001), (x, y + .785 - q * .016, zw + .0106), BLACK, bevel=0, fine=1)
            k.text("4417", .020, (x + .030, y + .84, zw + .0106), PAINT.of("a8241c"), font=SANS, depth=0, fine=1)
        else:
            k.text("RATES", .024, (x, y + .872, zw + .0106), BLACK, font=WIDE, depth=0, fine=1)
            for q, t in enumerate(("FLAG DROP  $3.50", "PER MILE  $2.70", "WAITING  50c/MIN", "PUDDLES ON SEAT  $20")):
                k.text(t, .0085, (x, y + .838 - q * .022, zw + .0106), BLACK, font=SANS, depth=0, fine=1)
    k.box((.36, .12, .10), (-c.me[0], c.T + .02, c.E - .13), CARD.of("d8c8a0"), (0, 8, 0), bevel=.002, fine=2) if c.E - c.cowl > .30 else None


def vault(k, c):
    """The back of an armored truck: steel shelves with sacks and boxes of coin, a seat for whoever sits with it."""
    y, w = c.floor, c.w * .95
    a, b = c.me[2] + .52, c.rear - .10
    grey = PAINT.of("7c8480")
    k.box((w * 2, .012, b - a), (0, y + .012, (a + b) / 2), STEEL.of("6a6e70"), bevel=0)
    wl, wt, top = wall(k, c, a, grey, y + .80, 14, GLASS)
    k.box((.30, .10, .05), (.1, y + .70, a), STEEL, bevel=.004)
    r = k.r
    for lvl in range(3):
        yy = y + .10 + lvl * .42
        k.box((.44, .020, b - a - .10), (-w + .23, yy, (a + b) / 2), STEEL, bevel=.002)
        k.box((.018, .06, b - a - .10), (-w + .45, yy + .025, (a + b) / 2), STEEL, bevel=.002)
        z = a + .20
        while z < b - .22:
            kind = (lvl + int(z * 7)) % 3
            if kind == 0:
                k.soft((.30, .24, .24), (-w + .23, yy + .125, z), CLOTH_SACK, (0, r.uniform(-20, 20), 0), .4, .5, n=6)
                k.cyl(.035, .06, (-w + .23, yy + .255, z), CLOTH_SACK, sides=8, bevel=.01, fine=2)
                k.box((.10, .08, .002), (-w + .385, yy + .12, z), WHITE, (0, 90, 0), bevel=0, fine=1)
                z += .28
            elif kind == 1:
                k.box((.34, .15, .24), (-w + .23, yy + .086, z), PLASTIC.of("2f4a6a"), bevel=.008)
                k.box((.36, .020, .26), (-w + .23, yy + .165, z), PLASTIC.of("2f4a6a").shade(.8), bevel=.004)
                k.box((.03, .03, .03), (-w + .41, yy + .15, z), PLASTIC.of("c8281c"), bevel=.003, fine=1)
                z += .30
            else:
                for q in range(3):
                    k.box((.30, .06, .16), (-w + .22, yy + .042 + q * .063, z), CARD, (0, r.uniform(-4, 4), 0), bevel=.002, fine=0 if q == 0 else 2)
                z += .22
    for lvl in range(3):
        k.tube([(-w + .45, y + .05, a + .06 + lvl * (b - a - .12) / 2), (-w + .45, y + 1.30, a + .06 + lvl * (b - a - .12) / 2)], .014, STEEL, 6)
    # A dolly strapped to the other side, and the jump seat.
    k.box((.04, .42, .40), (w - .03, y + .72, a + .34), VINYL.of("2c3034"), bevel=.012)
    k.box((.38, .06, .38), (w - .20, y + .44, a + .34), VINYL.of("2c3034"), bevel=.016)
    for s in (-1, 1):
        k.tube([(w - .10, y + .06, b - .42 + s * .18), (w - .06, y + 1.20, b - .42 + s * .18)], .015, PAINT.of("b8281c"), 8)
        k.cyl(.10, .05, (w - .12, y + .11, b - .42 + s * .23), RUBBER, (90, 0, 0), sides=16, bevel=.012)
    for q in (.30, .62, .94):
        k.tube([(w - .085, y + q, b - .60), (w - .085, y + q, b - .24)], .011, PAINT.of("b8281c"), 6)
    k.box((.22, .012, .40), (w - .22, y + .06, b - .42), STEEL, bevel=.002)


def fire(k, c):
    """The crew's bench behind the two in front: air bottles in the backrests, helmets on hooks, a map box, headsets."""
    y, w = c.floor, c.w * .95
    top = c.high - .12
    handset(k, (.05, c.T - .16, c.E + .05), (-14, 0, 0))
    k.box((.34, .34, .40), (0, y + .18, c.E + .36), CAST, bevel=.008)
    for i in range(4):
        k.box((.052, .24, .30), (-.105 + i * .070, y + .44, c.E + .36), PLASTIC.of(("b8281c", "e0b020", "2f6288", "e8e4dc")[i]), (-6, 0, 0), bevel=.003)
    for i in range(6):
        k.box((.030, .016, .018), (-.10 + i * .040, y + .356, c.E + .175), (PAINT.of("a8241c"), WHITE)[i % 2], bevel=.002, fine=2)
    zb = c.me[2] + 1.42
    if zb < c.rear - .2:
        for x in (-w * .72, -w * .25, w * .25, w * .72):
            k.soft((.44, .10, .42), (x, y + .42, zb - .20), VINYL.of("26282c"), puff=.12, round_=.35, n=6)
            for s in (-1, 1):
                k.soft((.12, .62, .10), (x + s * .15, y + .78, zb + .02), VINYL.of("26282c"), puff=.12, round_=.35, n=5)
            k.cyl(.070, .46, (x, y + .74, zb + .03), PAINT.of("e0b020"), sides=16, bevel=.03)
            k.cyl(.020, .05, (x, y + .50, zb + .03), CHROME, sides=8, fine=2)
            for q in (.62, .86):
                k.box((.155, .03, .15), (x, y + q, zb + .03), BLACK, bevel=.004, fine=2)
            k.push((x, y + 1.22, zb + .05), (18, 0, 0))
            k.lathe([(.17, -.02), (.165, 0), (.125, .012), (.118, .06), (.085, .115), (0, .135)], (0, 0, 0), PAINT.of("1c1c1e" if abs(x) > w * .5 else "d8a818"), sides=20, squash=(.86, 1.1))
            k.box((.020, .10, .20), (0, .085, 0), PAINT.of("1c1c1e"), bevel=.006, fine=2)
            k.box((.070, .080, .010), (0, .055, .145), PAINT.of("b8281c"), (-20, 0, 0), bevel=.003, fine=2)
            k.pop()
        k.box((w * 1.9, .34, .46), (0, y + .20, zb - .20), PAINT.of("5a5e60"), bevel=.008)
        k.box((w * 1.96, top - y, .03), (0, (top + y) / 2, zb + .16), PAINT.of("8a8e90"), bevel=.004)


CLOTH_SACK = FABRIC.of("b8a884")
EXTRA = {"taxi": taxi, "vault": vault, "fire": fire}


# --------------------------------------------------------------------------------------------------------------- all of it
def _cabin(name, row):
    look = LOOKS[name]

    @model("cabins", name, 1)
    def one(k, n):
        c = Space(row)
        k.push((0, -c.ride, 0))
        dash(k, c, look)
        column(k, c, look)
        pedals(k, c, look)
        console(k, c, look)
        seats(k, c, look)
        overhead(k, c, look)
        clutter(k, c, look)
        k.pop()

    @model("rims", name, 1)
    def wheel(k, n):
        rim(k, look, n)


def rim(k, look, n):
    r, kind = .185, look[11]
    skin = {"wood": WOOD.of("6a3416"), "two": PLASTIC.of(look[0]).shade(.8), "pad": BLACK, "bus": BLACK, "airbag": PLASTIC.of(look[0]).shade(.75)}.get(kind, LEATHER.of("1b1b1c"))
    thick = {"wood": .0125, "bus": .013, "two": .012, "airbag": .014}.get(kind, .0155)
    dark = PLASTIC.of(look[0]).shade(.7) if kind in ("airbag", "two") else BLACK
    N = 40
    ring = []
    for i in range(N):
        a = math.tau * i / N
        x, y = math.cos(a) * r, math.sin(a) * r
        if kind == "flat":
            y = max(y, -r * .86)
        ring.append((x, y, 0))
    rs = [thick] * N
    if kind in ("sport", "flat", "airbag"):           # thicker where the thumbs go
        rs = [thick * (1.16 if abs(math.sin(math.tau * i / N) - .30) < .14 else 1) for i in range(N)]
    k.tube(ring, rs, skin, 12, close=True)
    if kind == "wood":
        for i in range(8):
            a = math.tau * (i + .5) / 8
            k.cyl(.0035, .003, (math.cos(a) * r, math.sin(a) * r, thick - .0005), CHROME, (90, 0, 0), sides=8, bevel=0, fine=1)
    if kind in ("sport", "flat", "dish"):             # stitches, a mark at the top
        for i in range(60):
            a = math.tau * i / 60
            if kind != "flat" or math.sin(a) > -.8:
                k.box((.006, .0012, .0012), (math.cos(a) * (r - thick * .72), math.sin(a) * (r - thick * .72), thick * .72), PAINT.of("8a8a88" if kind != "sport" else "b83a2c"), (0, 0, math.degrees(a) + 32), bevel=0, fine=1)
        if kind == "dish":
            k.tube([(math.cos(a) * r, math.sin(a) * r, 0) for a in (1.50, 1.57, 1.64)], thick * 1.05, PAINT.of("e8c030"), 12, fine=2)
    hub_z = -.020 if kind != "dish" else -.055

    def spoke(deg, w0, w1, m, deep=.010):
        a = math.radians(deg)
        k.push((0, 0, 0), (0, 0, deg - 90))
        k.loft([[(-w, yy, zz - deep / 2), (w, yy, zz - deep / 2), (w * .92, yy, zz + deep / 2), (-w * .92, yy, zz + deep / 2)] for yy, w, zz in ((.03, w0, hub_z), (r * .55, (w0 + w1) / 2, hub_z * .75), (r - thick * .4, w1, -.002))], m)
        k.pop()

    if kind in ("wood", "dish"):
        m = CHROME if kind == "wood" else Mat("steel", "2a2b2d")
        for d in (10, 170, 270):
            spoke(d, .022, .017, m, .004)
            for q in (.45, .62, .78):
                a = math.radians(d)
                k.cyl(.0075 - q * .003, .0052, (math.cos(a) * r * q, math.sin(a) * r * q, hub_z * (1.1 - q * .8) + .0004), BLACK, (90, 0, 0), sides=10, bevel=0, fine=1)
        k.lathe([(.045, 0), (.044, .012), (.034, .022), (0, .026)], (0, 0, hub_z), BLACK if kind == "dish" else CHROME, (90, 0, 0), 24)
        for i in range(6):
            a = math.tau * i / 6
            k.cyl(.004, .003, (math.cos(a) * .038, math.sin(a) * .038, hub_z + .018), CHROME, (90, 0, 0), sides=6, bevel=0, fine=1)
        k.cyl(.020, .004, (0, 0, hub_z + .026), PAINT.of("a8241c" if kind == "wood" else "2448a0"), (90, 0, 0), sides=20, bevel=.001, fine=2)
    elif kind == "bus":
        for d in (90 + 60, 90 - 60, 270):
            spoke(d, .020, .014, BLACK)
        k.lathe([(.058, 0), (.056, .016), (.046, .026), (0, .030)], (0, 0, hub_z), BLACK, (90, 0, 0), 24)
        k.cyl(.030, .004, (0, 0, hub_z + .030), SATIN, (90, 0, 0), sides=20, bevel=.001, fine=2)
        k.ball(.016, (-.11, .148, .032), BLACK, 12, fine=2)
    elif kind == "two":                               # a wide bar right across
        k.soft((r * 1.86, .058, .030), (0, -.004, -.012), dark, puff=.12, round_=.42, n=7)
        k.soft((.150, .085, .036), (0, -.006, -.004), dark.shade(1.15), puff=.15, round_=.42, n=6)
        k.box((.050, .012, .003), (0, 0, .0145), SATIN, bevel=.001, fine=2)
        for s in (-1, 1):
            k.box((.030, .018, .004), (s * .105, -.004, .0050), dark.shade(1.6), bevel=.002, fine=2)
    else:
        spokes = {"airbag": (8, 172, 236, 304), "pad": (0, 180, 250, 290), "sport": (12, 168, 270), "flat": (6, 174, 270)}[kind]
        for d in spokes:
            spoke(d, .024 if kind != "airbag" else .021, .017, SATIN.shade(.7) if kind in ("sport", "flat") and d > 200 else dark, .016)
        size = {"airbag": (.150, .118), "pad": (.165, .135), "sport": (.105, .098), "flat": (.110, .088)}[kind]
        k.soft((size[0], size[1], .046), (0, -.006, -.010), dark.shade(1.1), puff=.18, round_=.44, n=8)
        k.cyl(.0135, .003, (0, .004, .0130), CHROME, (90, 0, 0), sides=20, bevel=.001, fine=2)
        k.cyl(.0105, .001, (0, .004, .0148), PAINT.of("1c3a6a"), (90, 0, 0), sides=18, bevel=0, fine=1)
        if kind in ("flat", "airbag"):
            for s in (-1, 1):
                for q in range(3):
                    k.box((.014, .009, .004), (s * (.092 + (q % 2) * .017), .020 - (q // 2) * .013, .001), dark.shade(1.9), bevel=.001, fine=1)
    k.cyl(.026, .06, (0, 0, -.055), dark, (90, 0, 0), sides=16, bevel=0)


for _n, _r in cabin_space.cars().items():
    if _n in LOOKS:
        _cabin(_n, _r)
