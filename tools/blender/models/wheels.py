"""The wheels of each car of data/cars.json: look 0 = front, 1 = rear where those are wider. The axle at the origin, outside = +x."""
import json
import math
import os

from kit import CHROME, PAINT, PLASTIC, STEEL, Mat
from . import cabin_space, model

TAU = math.tau
FONT = "C:/Windows/Fonts/impact.ttf"
TIRE = Mat("rubber", "1b1b1c")
WORN = Mat("rubber", "28282a")
ALLOY = Mat("steel", "b4b7ba")
DARK = Mat("steel", "3a3c3f")
DISC = Mat("steel", "77716a")
HOLE = PLASTIC.of("0b0b0c")

# rim, its color, tire, how much of the radius the rim takes
LOOKS = {
    "marquess": ("wires", ALLOY, "road", .68), "fareway": ("dish", Mat("steel", "2c2e30"), "road", .68),
    "patrol": ("dish", Mat("steel", "17181a"), "road", .68), "patrol_slick": ("dish", Mat("steel", "17181a"), "road", .68),
    "patrol_suv": ("dish", Mat("steel", "17181a"), "all", .64),
    "plover": ("cap", PLASTIC.of("a9adb0"), "road", .68), "wren": ("six", ALLOY, "road", .70),
    "sleet": ("rally", PAINT.of("b8923a"), "sport", .72), "kite": ("star", ALLOY, "sport", .70),
    "timberline": ("wagon", CHROME, "mud", .60), "cityworks": ("holes", PAINT.of("d8d8d0"), "all", .62),
    "hookline": ("truck", PAINT.of("d8d8d0"), "all", .64), "packmule": ("holes", PAINT.of("9a9c9a"), "road", .64),
    "lifeline": ("holes", PAINT.of("e4e4de"), "road", .64), "vandal": ("mag", CHROME, "letters", .66),
    "estate22": ("fins", ALLOY, "road", .68), "overlook": ("blade", ALLOY, "all", .64),
    "raijin": ("mesh", Mat("steel", "8a8d92"), "sport", .74), "sorano160": ("mini", PAINT.of("e8e6de"), "sport", .68),
    "lumen": ("aero", PLASTIC.of("8d9298"), "road", .72), "longliner": ("truck", ALLOY, "road", .66),
    "bulwark": ("truck", Mat("steel", "2a2c2c"), "mud", .62), "hosewright": ("truck", CHROME, "road", .66),
}


def lobe(k, deg, pts, mat, fine=0):
    """A spoke. pts = [radius, half its width, z of its face, how deep]."""
    k.push((0, 0, 0), (0, 0, deg - 90))
    rows = []
    for r, w, z, deep in pts:
        rows.append([(-w, r, z - deep), (w, r, z - deep), (w, r, z - w * .28), (w * .62, r, z), (-w * .62, r, z), (-w, r, z - w * .28)])
    if k.lod:
        rows = [[p[0], p[1], p[3], p[4]] for p in rows]
        rows = rows if k.lod == 1 else [rows[0], rows[-1]]
    k.loft(rows, mat, angle=35, fine=fine)
    k.pop()


def around(n, r, start=0.0):
    return [(math.cos(start + TAU * i / n) * r, math.sin(start + TAU * i / n) * r, math.degrees(start + TAU * i / n)) for i in range(n)]


def nuts(k, n, r, z, mat=CHROME, size=.0095, start=0.3):
    for x, y, a in around(n, r, start):
        k.cyl(size, .018, (x, y, z + .006), mat, (90, 0, 0), sides=6, bevel=.002 if k.lod == 0 else 0, fine=2)


def tire(k, r, h, rim, kind):
    n = (48, 24, 14)[k.lod]
    turn = (90, 0, 0)
    shoulder = .93 if kind == "mud" else .955
    out = [(rim, h * .84), (rim + (r - rim) * .16, h * .97), (rim + (r - rim) * .50, h), (r * shoulder, h * .95), (r * .985, h * .80)]
    if k.lod == 0 and kind != "mud":
        tread = []
        for q in ((.42, .0) if kind == "sport" else (.52, .17, -.17, -.52)):
            tread += [(r, h * (q + .055)), (r - .007, h * (q + .035)), (r - .007, h * (q - .035)), (r, h * (q - .055))]
        tread = sorted(tread, key=lambda p: -p[1])
    else:
        tread = []
    prof = out + [(r, h * .66)] + tread + [(r, -h * .66)] + [(a, -z) for a, z in out[::-1]]
    if kind == "mud":
        prof = [(a if a < r * .97 else a - .012, z) for a, z in prof]
    k.lathe(prof[::-1], (0, 0, 0), TIRE, turn, sides=n)
    if kind == "mud":
        m = 26 if k.lod < 2 else 0
        for i in range(m):
            for s in (-1, 1):
                a = 360 * (i + (.5 if s > 0 else 0)) / m
                k.push((0, 0, 0), (0, 0, a))
                k.box((.026, r * .17, h * .62), (r - .012, 0, s * h * .48), TIRE, (0, 0, 0), bevel=.003 if k.lod == 0 else 0)
                k.box((.034, r * .10, .010), (r * .925, 0, s * h * .935), TIRE, (0, 0, 0), bevel=0, fine=1)
                k.pop()
        for i in range(m // 2):
            k.push((0, 0, 0), (0, 0, 360 * i / 13))
            k.box((.022, r * .15, h * .26), (r - .011, 0, 0), WORN, (14, 0, 0), bevel=0, fine=1)
            k.pop()
    elif k.lod == 0:                                    # cuts across its shoulders
        m = 44
        for i in range(m):
            for s in (-1, 1):
                k.push((0, 0, 0), (0, 0, 360 * (i + (.5 if s > 0 else 0)) / m))
                k.box((.010, .0045, h * .26), (r - .0066, 0, s * h * .72), HOLE, (0, s * -14, 0), bevel=0)
                k.pop()
    # What is written on its side.
    if k.lod == 0:
        white = kind == "letters"
        words = {"road": ("CORVID", "TOURING 60"), "sport": ("HALCYON", "R-SPEC"), "all": ("CORVID", "ALL TERRAIN"), "mud": ("GRIZZLE", "MUD KING"), "letters": ("BRANNOCK", "WIDE OVAL")}[kind]
        at = rim + (r - rim) * .54
        size = (r - rim) * (.42 if white else .30)
        for w, start in zip(words, (90, 270)):
            step = math.degrees(size * .66 / at)
            a = start + step * (len(w) - 1) / 2
            for c in w:
                if c != " ":
                    q = math.radians(a)
                    k.text(c, size, (math.cos(q) * at, math.sin(q) * at, h * 1.004), PAINT.of("d8d4c8") if white else Mat("rubber", "3a3a3c"), (0, 0, a - 90), font=FONT, depth=0, fine=1)
                a -= step
        ring = [(rim + (r - rim) * .20, h * .982), (rim + (r - rim) * .215, h * 1.006), (rim + (r - rim) * .23, h * .984)]
        k.lathe(ring[::-1], (0, 0, 0), WORN, turn, sides=n, fine=1)


def barrel(k, rim, h, mat, lip=.012, deep=.55):
    """The bowl everything sits in: its lip, how deep it goes, darkness and the brake behind."""
    n = (40, 20, 12)[k.lod]
    turn = (90, 0, 0)
    k.lathe([(rim * .90, -h * deep), (rim * .915, h * .45), (rim - lip, h * .74), (rim - lip * .4, h * .86), (rim + .003, h * .89), (rim + .004, h * .80)][::-1], (0, 0, 0), mat, turn, sides=n)
    k.lathe([(rim * .92, -h * deep), (0, -h * deep)], (0, 0, 0), HOLE, turn, sides=n)
    k.lathe([(rim * .74, -h * .12), (rim * .74, -h * .06), (rim * .40, -h * .06), (rim * .38, h * .02), (0, h * .02)], (0, 0, 0), DISC, turn, sides=n, fine=0)
    k.box((.012, .030, .014), (rim * .955 * math.cos(2.2), rim * .955 * math.sin(2.2), h * .72), Mat("steel", "8a8a88"), (0, 0, 126), bevel=.002, fine=2)       # a balance weight
    x, y = math.cos(.62) * rim * .86, math.sin(.62) * rim * .86
    k.cyl(.0035, .035, (x, y, h * .66), HOLE, (90, 0, 0), sides=8, bevel=0, fine=2)             # and the valve


def plate(k, rim, z, mat, holes, hole, at, dome=.02, square=False, sides=0):
    """A steel disc with holes round it, dished towards the middle."""
    n = sides or (40, 20, 12)[k.lod]
    k.lathe([(rim * .91, z - .012), (rim * .84, z + .004), (rim * .70, z + dome * .4), (rim * .52, z + dome), (rim * .42, z + dome * .5), (rim * .34, z), (0, z)], (0, 0, 0), mat, (90, 0, 0), sides=n)
    for x, y, a in around(holes, rim * at):
        if square:
            k.box((hole * .9, hole * 1.9, .004), (x, y, z + dome * .42), HOLE, (0, 0, a), bevel=0, fine=2)
        else:
            k.cyl(hole, .004, (x, y, z + dome * .50), HOLE, (90, 0, 0), sides=14 if k.lod == 0 else 8, bevel=0, fine=2)
            k.tube([(x + math.cos(TAU * i / 12) * hole, y + math.sin(TAU * i / 12) * hole, z + dome * .52) for i in range(12)], .0022, mat, 5, close=True, fine=1)


def center(k, r, z, mat, badge=None, tall=.016):
    k.lathe([(r, z), (r * .96, z + tall * .7), (r * .75, z + tall), (0, z + tall * 1.05)], (0, 0, 0), mat, (90, 0, 0), sides=(24, 14, 8)[k.lod])
    if badge:
        k.cyl(r * .56, .002, (0, 0, z + tall * 1.06), PAINT.of(badge), (90, 0, 0), sides=18, bevel=0, fine=2)


def rimmed(k, kind, m, rim, h):
    z = h * .62
    lug = 5
    if kind in ("dish", "wagon", "holes"):
        barrel(k, rim, h, m)
        if kind == "dish":
            plate(k, rim, h * .42, m, 10, rim * .075, .72)
            center(k, rim * .36, h * .44, CHROME, None, .042)
            nuts(k, 5, rim * .43, h * .46)
        elif kind == "wagon":
            plate(k, rim, h * .30, m, 8, rim * .125, .67, .03)
            nuts(k, 6, rim * .36, h * .34)
            center(k, rim * .20, h * .32, CHROME, "a8241c", .05)
        else:
            plate(k, rim, h * .36, m, 12, rim * .055, .74, .024, True)
            nuts(k, 6, rim * .38, h * .40, STEEL)
            center(k, rim * .22, h * .36, CHROME.shade(.8), None, .034)
    elif kind == "truck":
        barrel(k, rim, h, m)
        plate(k, rim, h * .10, m, 10, rim * .085, .76, .045)
        nuts(k, 10, rim * .50, h * .10 + .045, CHROME, .0125)
        center(k, rim * .30, h * .12, CHROME if m is not DARK else STEEL, None, .075)
        k.cyl(rim * .20, .010, (0, 0, h * .12 + .082), STEEL, (90, 0, 0), sides=8, bevel=.002, fine=1)
    elif kind in ("cap", "wires", "aero"):               # something that covers the whole rim
        barrel(k, rim, h, DARK)
        n = (40, 20, 12)[k.lod]
        top = h * .80
        if kind == "cap":
            k.lathe([(rim * .985, top - .012), (rim * .965, top + .002), (rim * .88, top + .006), (rim * .80, top - .004), (rim * .30, top + .004), (0, top + .006)], (0, 0, 0), m, (90, 0, 0), sides=n)
            for x, y, a in around(9, rim * .61):
                k.box((rim * .36, rim * .155, .006), (x, y, top + .0015), HOLE, (0, 0, a), bevel=.004 if k.lod == 0 else 0)
                k.box((rim * .40, .006, .006), (x * 1.0, y * 1.0, top + .0045), m.shade(1.1), (0, 0, a), bevel=0, fine=1)
            center(k, rim * .22, top + .003, m.shade(.92), "1f3f78", .008)
        elif kind == "wires":
            k.lathe([(rim * .985, top - .012), (rim * .965, top + .004), (rim * .90, top + .006), (rim * .86, top - .010), (rim * .30, top - .020), (0, top - .02)], (0, 0, 0), CHROME, (90, 0, 0), sides=n)
            many = (40, 20, 0)[k.lod]
            for i in range(many):
                a, b = TAU * i / many, TAU * (i + (2.2 if i % 2 else -2.2) * many / 40) / many
                k.tube([(math.cos(a) * rim * .27, math.sin(a) * rim * .27, top + .012), (math.cos(b) * rim * .87, math.sin(b) * rim * .87, top - .002)], .0022, CHROME, 4)
            center(k, rim * .28, top - .012, CHROME, "6a1c22", .034)
        else:
            k.lathe([(rim * .99, top - .014), (rim * .97, top), (rim * .60, top + .012), (rim * .26, top + .010), (0, top + .010)], (0, 0, 0), m, (90, 0, 0), sides=n)
            for x, y, a in around(5, rim * .73):
                k.cut([(-rim * .20, -rim * .10), (rim * .20, -rim * .05), (rim * .20, rim * .07), (-rim * .12, rim * .02)], .012, (x, y, top + .004), HOLE, (0, 0, a), bevel=0)
                k.box((rim * .52, .005, .004), (x * .86, y * .86, top + .0115), ALLOY, (0, 0, a + 9), bevel=0, fine=2)
            center(k, rim * .17, top + .009, m.shade(.8), "d8dce0", .005)
    else:
        barrel(k, rim, h, m, .018 if kind == "mag" else .012)
        n, a0 = {"six": (6, 0), "rally": (6, 0), "star": (5, 90), "blade": (5, 90), "mag": (5, 90), "fins": (20, 0), "mesh": (10, 0), "mini": (8, 0)}[kind]
        for i in range(n):
            a = a0 + 360 * i / n
            if kind == "six":
                lobe(k, a, [(rim * .14, .021, z, .02), (rim * .5, .019, z + .004, .02), (rim * .93, .027, z - .006, .02)], m)
            elif kind == "rally":
                for s in (-1, 1):
                    lobe(k, a + s * 9, [(rim * .16, .010, z - .004, .02), (rim * .55, .010, z + .002, .02), (rim * .93, .013, z - .002, .02)], m)
            elif kind == "star":
                lobe(k, a, [(rim * .10, .044, z, .022), (rim * .5, .034, z + .006, .022), (rim * .93, .050, z - .008, .02)], m)
                k.push((0, 0, 0), (0, 0, a - 90))
                k.box((.010, rim * .42, .003), (0, rim * .62, z + .0015), HOLE, (-4, 0, 0), bevel=0, fine=1)
                k.pop()
            elif kind == "blade":
                lobe(k, a, [(rim * .12, .036, z, .024), (rim * .5, .030, z + .010, .024), (rim * .93, .036, z - .006, .022)], m)
                lobe(k, a, [(rim * .30, .012, z + .012, .008), (rim * .82, .014, z + .008, .008)], DARK, 1)
            elif kind == "mag":
                lobe(k, a, [(rim * .12, .040, h * .20, .02), (rim * .45, .027, h * .30, .02), (rim * .92, .044, h * .16, .02)], Mat("steel", "5a5c5e"))
                lobe(k, a, [(rim * .34, .012, h * .30 + .006, .006), (rim * .86, .020, h * .20 + .005, .006)], CHROME, 2)
            elif kind == "fins":
                lobe(k, a, [(rim * .30, .008, z + .006, .02), (rim * .60, .010, z + .004, .02), (rim * .93, .014, z - .002, .02)], m, 0 if i % 2 == 0 else 2)
            elif kind == "mesh":
                for s in (-1, 1):
                    k.tube([(math.cos(math.radians(a)) * rim * .18, math.sin(math.radians(a)) * rim * .18, z - .006), (math.cos(math.radians(a + s * 8)) * rim * .55, math.sin(math.radians(a + s * 8)) * rim * .55, z + .004), (math.cos(math.radians(a + s * 13)) * rim * .94, math.sin(math.radians(a + s * 13)) * rim * .94, z + .002)], [.011, .0085, .0095], m, 6, least=3)
            else:
                lobe(k, a, [(rim * .22, .020, z - .010, .02), (rim * .55, .015, z, .02), (rim * .93, .024, z + .002, .02)], m)
        zc = h * .24 if kind == "mag" else z
        four = kind in ("mini", "six", "rally")
        k.lathe([(rim * .31, zc - .022), (rim * .31, zc - .004), (rim * .27, zc + .003), (0, zc + .003)], (0, 0, 0), m if kind != "mag" else Mat("steel", "5a5c5e"), (90, 0, 0), sides=(28, 16, 10)[k.lod])
        nuts(k, 4 if four else lug, rim * .215, zc + .002, CHROME, .0085)
        center(k, rim * .125, zc + .003, CHROME if kind in ("mag", "fins") else m.shade(.85), {"rally": "1f3a78", "sleet": "1f3a78", "mag": "1a1a1c", "mesh": "a8241c", "mini": "1a1a1c"}.get(kind, "24303c"), .014 if kind != "mag" else .030)


def _wheels(name, row):
    kind, m, sort, much = LOOKS[name]
    with open(os.path.join(cabin_space.ROOT, "data", "car_specs", row.get("spec", name) + ".json"), encoding="utf-8") as f:
        spec = json.load(f)
    ax = [(spec[a]["radius"], spec[a]["width"]) for a in ("front", "rear")]

    @model("wheels", name, 1 if ax[0] == ax[1] else 2)
    def one(k, n):
        r, w = ax[n]
        k.push((0, 0, 0), (0, 90, 0))
        tire(k, r, w / 2, r * much, sort)
        rimmed(k, kind, m, r * much, w / 2)
        k.pop()


for _n, _r in cabin_space.cars().items():
    if _n in LOOKS:
        _wheels(_n, _r)
