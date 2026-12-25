"""What is bolted to the city: covers and grates in the ground, ladders and boxes on walls, barriers, neon; and what an
office, a kitchen and a station still lacked. Props like in street.py, furniture like in shops.py."""
import math

from kit import CARD, CAST, CHROME, CONCRETE, FABRIC, FOAM, GLASS, LEATHER, PAINT, PAPER, PLASTIC, RAW, RUBBER, RUST, STEEL, STONE, WOOD, ZINC, Mat, glow
from .guns import HOLE
from .rough import WHITE, parted
from .shops import BLACK, RED, VINYL, f_
from .street import IRON, prop
from .tools import BRASS, HEAVY, SANS, TAU, ring, rod

YELLOW = PAINT.of("e0a81c")
ORANGE = PLASTIC.of("e0601c")
GRAY = PAINT.of("8a9094")


# --------------------------------------------------------------------------------------------------------- in the ground
@parted("ground_cover", {"": [0, 1], "__drain": [2], "__tree": [3]})
def ground_cover(k, n):
    """A manhole lid, a drain, the grate round a tree. All but flush with the street."""
    if n < 2:
        k.lathe([(0, 0), (.36, 0), (.37, .006), (.34, .012), (.335, .006), (.33, .010), (0, .010)], (0, 0, 0), CAST.of("3a3634"), sides=36, edges=(2, 3, 4))
        for r in (.10, .19, .28):
            m = int(r * TAU / (.055 if n == 0 else .08))
            for i in range(m):
                a = TAU * i / m
                k.box((.026, .006, .026), (math.cos(a) * r, .012, math.sin(a) * r), CAST.of("4a4542"), (0, -math.degrees(a), 0), bevel=.002, fine=2 if i % 2 == 0 else 1)
        for s in (-1, 1):
            k.box((.05, .002, .022), (s * .235, .0105, 0), HOLE, bevel=0, fine=2)
        for i, c in enumerate("SEWER" if n == 0 else "PORT HALLOWAY CITY LIGHT"):
            if c != " ":
                a = (i - (2 if n == 0 else 11)) * (.30 if n == 0 else .15)
                k.push((0, .0105, 0), (0, -math.degrees(a), 0))
                k.text(c, .045, (0, 0, -.235), CAST.of("5a5552"), (-90, 0, 0), font=HEAVY, depth=.003, fine=2)
                k.pop()
        return
    if n == 2:
        k.box((.62, .012, .46), (0, .003, 0), HOLE, bevel=0)
        for s in (-1, 1):
            k.box((.66, .020, .035), (0, .008, s * .232), CAST.of("3a3634"), bevel=.004)
            k.box((.035, .020, .50), (s * .318, .008, 0), CAST.of("3a3634"), bevel=.004)
        for i in range(13):
            k.box((.018, .020, .44), (-.276 + i * .046, .008, 0), CAST.of("3a3634"), bevel=.004)
        k.box((.60, .020, .022), (0, .008, 0), CAST.of("3a3634"), bevel=.004, fine=2)
        return
    k.box((1.2, .006, 1.2), (0, .000, 0), Mat("concrete", "2e2118"), bevel=0)
    for q in range(4):
        k.push((0, 0, 0), (0, q * 90, 0))
        k.box((1.24, .024, .04), (0, .008, .60), CAST.of("3a3634"), bevel=.004)
        for i in range(8):
            r = .24 + i * .046
            w = r * 2
            k.box((w, .018, .022), (0, .009, r), CAST.of("3a3634"), bevel=.003, fine=0 if i % 2 == 0 else 2)
        k.box((.022, .020, .36), (0, .009, .42), CAST.of("3a3634"), bevel=.003)
        k.pop()
    for q in range(4):
        k.push((0, 0, 0), (0, 45 + q * 90, 0))
        k.box((.026, .022, .50), (0, .010, .58), CAST.of("3a3634"), bevel=.003)
        k.pop()


# -------------------------------------------------------------------------------------------------------------- barriers
@parted("road_barrier", {"": [0], "__crowd": [1], "__water": [2, 3], "__drum": [4]})
def road_barrier(k, n):
    """A sawhorse with its lamp, a crowd fence, water-filled plastic, a road drum."""
    if n == 0:
        for s in (-1, 1):
            for z in (-1, 1):
                rod(k, (s * .48, 0, z * .26), (s * .48, 1.02, z * .03), .018, ZINC, 8)
            rod(k, (s * .48, .30, -.19), (s * .48, .30, .19), .010, ZINC, 6, fine=2)
        for y, z in ((.86, .075), (.55, .150)):
            k.box((1.22, .20, .020), (0, y, z), WHITE, (12, 0, 0), bevel=.003)
            for i in range(5):
                k.cut([(-.09, -.099), (.02, -.099), (.13, .099), (.02, .099)], .002, (-.46 + i * .23, y, z + .0115), ORANGE, (12, 0, 0), bevel=0)
        k.box((.12, .07, .07), (.42, 1.06, 0), YELLOW, bevel=.01)
        k.push((.42, 1.17, 0))
        k.cyl(.085, .045, (0, 0, 0), glow("ff9a20", 1.6), (90, 0, 0), sides=24)
        k.lathe([(.083, -.03), (.093, -.03), (.093, .03), (.083, .03)], (0, 0, 0), YELLOW, (90, 0, 0), sides=24)
        k.pop()
    elif n == 1:
        k.tube([(-1.08, .20, 0), (-1.08, .98, 0), (-.98, 1.08, 0), (.98, 1.08, 0), (1.08, .98, 0), (1.08, .20, 0)], .019, ZINC, 10)
        rod(k, (-1.08, .22, 0), (1.08, .22, 0), .016, ZINC, 8)
        for i in range(17):
            rod(k, (-.96 + i * .12, .22, 0), (-.96 + i * .12, 1.08, 0), .0075, ZINC, 6)
        for x in (-.75, .75):
            k.tube([(x, .22, 0), (x, .05, .10), (x, .012, .30)], .014, ZINC, 7)
            k.tube([(x, .22, 0), (x, .05, -.10), (x, .012, -.30)], .014, ZINC, 7)
        for y in (.35, .85):
            k.tube([(1.08, y, 0), (1.13, y, 0), (1.13, y - .06, 0)], .007, ZINC, 5, fine=2)
        k.box((.62, .34, .006), (0, .70, .022), WHITE, bevel=.002)
        k.text("EVENT STAFF ONLY", .062, (0, .72, .026), BLACK, font=HEAVY, depth=0, fine=2)
    elif n < 4:
        c = ORANGE if n == 2 else PLASTIC.of("e4e2da")
        k.cut([(-.28, 0), (.28, 0), (.28, .10), (.15, .30), (.11, .92), (.07, .98), (-.07, .98), (-.11, .92), (-.15, .30), (-.28, .10)], 1.70, (0, 0, 0), c, (0, 90, 0), bevel=.025)
        for x in (-.52, 0, .52):
            for s in (-1, 1):
                k.box((.20, .42, .012), (x, .60, s * .135), c.shade(.82), (-s * 4, 0, 0), bevel=.005, fine=2)
        k.cyl(.05, .03, (.55, .985, 0), BLACK, sides=14, fine=2)
        for x in (-.45, .35):
            k.box((.20, .11, .10), (x, .05, .245), HOLE, bevel=.01, fine=2)
        k.box((.10, .20, .05), (.86, .80, 0), c, bevel=.012)
        k.text("CASCARA DOT", .075, (0, .885, .125), WHITE if n == 2 else BLACK, (-4, 0, 0), font=HEAVY, depth=0, fine=2)
    else:
        k.lathe([(0, 0), (.36, 0), (.37, .05), (.31, .07), (.30, .08)], (0, 0, 0), RUBBER, sides=28)
        for i in range(5):
            y = .07 + i * .17
            r = .285 - i * .016
            k.lathe([(r, 0), (r - .010, .165), (r - .016, .17)], (0, y, 0), ORANGE if i % 2 == 0 else WHITE, sides=28)
        k.lathe([(.206, 0), (.17, .02), (0, .02)], (0, .92, 0), ORANGE, sides=28)
        k.tube([(-.08, .93, 0), (-.06, 1.03, 0), (.06, 1.03, 0), (.08, .93, 0)], .016, ORANGE, 7)


# -------------------------------------------------------------------------------------------------------------- on walls
@parted("wall_box", {"": [0, 1], "__electric": [2, 3], "__alarm": [4], "__hose": [5]})
def wall_box(k, n):
    """Gas and power meters, a breaker panel, a fire bell, a hose reel. Back at z = 0, the floor at y = 0."""
    if n < 2:
        k.tube([(-.14, 0, .10), (-.14, .72, .10), (-.14, .80, .13), (-.06, .80, .13)], .021, YELLOW if n else GRAY, 8)
        k.cyl(.050, .05, (-.14, .52, .10), CAST, sides=14)
        k.cyl(.075, .035, (-.14, .52, .155), GRAY, (90, 0, 0), sides=22)
        k.box((.05, .018, .05), (-.14, .28, .13), BRASS, bevel=.004)
        k.box((.23, .28, .15), (.06, .66, .12), GRAY, bevel=.035)
        k.box((.16, .11, .02), (.06, .71, .200), BLACK, bevel=.006)
        for i in range(4):
            k.cyl(.015, .002, (.005 + i * .037, .725, .2105), PAPER, (90, 0, 0), sides=12, fine=2)
            k.box((.0015, .012, .001), (.005 + i * .037, .730, .2118), BLACK, (0, 0, i * 77), bevel=0, fine=1)
        k.text("CU FT", .016, (.06, .690, .2105), WHITE, font=SANS, depth=0, fine=1)
        k.tube([(.14, .82, .12), (.14, .90, .12), (.14, .94, .06), (.14, .94, 0)], .021, YELLOW if n else GRAY, 8)
    elif n == 2:
        rod(k, (0, 0, .05), (0, 1.25, .05), .026, GRAY, 10)
        rod(k, (0, 1.65, .05), (0, 2.60, .05), .026, GRAY, 10)
        k.box((.26, .44, .10), (0, 1.45, .05), GRAY, bevel=.012)
        k.push((0, 1.50, .10), (90, 0, 0))
        k.lathe([(.088, 0), (.098, 0), (.098, .018), (.088, .022)], (0, 0, 0), ZINC, sides=26)
        k.lathe([(0, 0), (.088, 0)], (0, .012, 0), PAPER, sides=20)
        k.lathe([(.086, .02), (.080, .075), (.055, .095), (0, .100)], (0, 0, 0), GLASS, sides=24)
        k.pop()
        for i in range(5):
            k.cyl(.0125, .002, (-.052 + i * .026, 1.525, .1135), BLACK, (90, 0, 0), sides=10, fine=2)
        k.text("KWH", .018, (0, 1.475, .1135), BLACK, font=HEAVY, depth=0, fine=1)
        k.pane(.10, .06, (0, 1.29, .102), "danger", gloss=.3, fine=2)
    elif n == 3:
        k.box((.38, .78, .10), (0, 1.45, .05), GRAY, bevel=.008)
        k.push((-.19, 1.45, .102), (0, -105, 0))
        k.box((.37, .76, .012), (.185, 0, 0), GRAY, bevel=.004)
        k.box((.20, .30, .001), (.185, .10, .0066), PAPER, bevel=0, fine=2)
        k.pop()
        k.box((.30, .66, .006), (0, 1.45, .102), CAST, bevel=.002)
        for i in range(10):
            for s in (-1, 1):
                k.box((.085, .040, .022), (s * .047, 1.68 - i * .048, .115), BLACK, bevel=.003, fine=0 if i % 2 == 0 else 2)
                k.box((.026, .014, .014), (s * .020 + (s * .012 if (i * 3 + s) % 7 == 0 else 0), 1.68 - i * .048, .130), WHITE if (i * 3 + s) % 7 else RED, bevel=.002, fine=2)
        for x in (-.10, .08):
            rod(k, (x, 1.84, .05), (x, 2.60, .05), .016, ZINC, 8)
    elif n == 4:
        k.cyl(.125, .05, (0, 2.45, .055), RED, (90, 0, 0), sides=30, bevel=.018)
        k.cyl(.020, .02, (0, 2.45, .090), CHROME, (90, 0, 0), sides=12)
        k.box((.10, .10, .035), (0, 2.45, .018), CAST, bevel=.004)
        k.box((.12, .15, .05), (0, 1.25, .025), RED, bevel=.008)
        k.box((.085, .035, .012), (0, 1.24, .055), WHITE, bevel=.003)
        k.text("FIRE", .030, (0, 1.295, .0505), WHITE, font=HEAVY, depth=0, fine=2)
        k.text("PULL DOWN", .012, (0, 1.24, .0615), BLACK, font=HEAVY, depth=0, fine=1)
        rod(k, (0, 1.33, .012), (0, 2.38, .012), .009, RED, 6)
    else:
        k.box((.80, .90, .20), (0, 1.25, .10), RED, bevel=.008)
        k.box((.70, .80, .004), (0, 1.25, .201), HOLE, bevel=0)
        k.push((0, 1.27, .215), (90, 0, 0))
        k.lathe([(.04, -.02), (.30, -.02), (.31, 0), (.31, .008), (.04, .008)], (0, 0, 0), RED.shade(.9), sides=34)
        k.pop()
        for i in range(5):
            r = .10 + i * .045
            k.tube([(math.cos(TAU * j / 20) * r, 1.27 + math.sin(TAU * j / 20) * r, .238) for j in range(20)], .021, FABRIC.of("d8cca8"), 7, close=True)
        k.cyl(.05, .06, (0, 1.27, .24), BRASS, (90, 0, 0), sides=18)
        k.tube([(.28, 1.24, .24), (.32, 1.05, .25), (.24, .94, .25)], .021, FABRIC.of("d8cca8"), 7)
        k.lathe([(.024, 0), (.026, .05), (.012, .17), (.016, .18), (0, .18)], (.24, .94, .25), BRASS, (0, 0, 100), sides=14)
        k.box((.78, .88, .006), (0, 1.25, .285), GLASS, bevel=0)
        for s in (-1, 1):
            k.box((.05, .90, .10), (s * .40, 1.25, .24), RED, bevel=.006)
            k.box((.84, .05, .10), (0, 1.25 + s * .45, .24), RED, bevel=.006)
        k.text("FIRE HOSE", .060, (0, 1.60, .290), WHITE, font=HEAVY, depth=0, fine=2)


@prop("fire_escape")
def fire_escape(k, n):
    """One floor of it, 10 feet: a landing, the flight up to the next. The wall is at z = 0. They stack."""
    w, d, h = 3.4, 1.15, 3.05
    m = IRON
    for z in (.08, d):
        k.box((w, .10, .05), (0, -.05, z), m, bevel=.004)
    for x in (-w / 2, -w / 6, w / 6, w / 2):
        k.box((.05, .10, d), (x, -.05, d / 2), m, bevel=.004)
    for i in range(28):
        x = -w / 2 + .06 + i * .1215
        if -.95 < x < 1.15 and k.lod == 2 and i % 2:
            continue
        k.box((.030, .022, d - .06), (x, .008, d / 2), m, bevel=0, fine=0 if i % 2 == 0 else 1)
    for y in (.55, 1.05):
        k.tube([(-w / 2, y, .04), (-w / 2, y, d), (w / 2, y, d), (w / 2, y, .04)], .016, m, 7)
    for i in range(15):
        x = -w / 2 + i * w / 14
        rod(k, (x, 0, d), (x, 1.05, d), .009 if i % 7 else .018, m, 6, fine=0 if i % 7 == 0 else (2 if i % 2 == 0 else 1))
    for s in (-1, 1):
        for z in (.35, .70):
            rod(k, (s * w / 2, 0, z), (s * w / 2, 1.05, z), .009, m, 6, fine=2)
        k.tube([(s * w / 2, -.08, d), (s * w / 2, -.72, .02)], .018, m, 7)
        k.box((.12, .16, .02), (s * w / 2, -.72, .01), m, bevel=.003, fine=2)
    # the flight
    steps = 13
    x0, x1 = 1.10, -1.05
    for z in (.36, .92):
        k.push(((x0 + x1) / 2, h / 2, z), (0, 0, math.degrees(math.atan2(h, x1 - x0))))
        k.box((math.hypot(h, x1 - x0), .13, .014), (0, 0, 0), m, bevel=.002)
        k.pop()
        k.tube([(x0, .85, z), (x1, h + .85, z)], .013, m, 7)
        for i in range(4):
            q = (i + .5) / 4
            rod(k, (x0 + (x1 - x0) * q, h * q, z), (x0 + (x1 - x0) * q, h * q + .85, z), .009, m, 6, fine=2)
    for i in range(1, steps):
        q = i / steps
        k.box((.20, .018, .55), (x0 + (x1 - x0) * q, h * q, .64), m, bevel=0)


@prop("wall_ladder")
def wall_ladder(k, n):
    """Up to a roof, 13 feet, with its cage."""
    for s in (-1, 1):
        k.tube([(s * .22, .30, .18), (s * .22, 4.0, .18), (s * .22, 4.75, .16), (s * .22, 4.95, -.05), (s * .22, 4.75, -.22)], .020, GRAY, 8)
        for y in (.6, 2.2, 3.8):
            k.box((.05, .05, .18), (s * .22, y, .09), GRAY, bevel=.004)
    for i in range(13):
        rod(k, (-.22, .45 + i * .30, .18), (.22, .45 + i * .30, .18), .011, GRAY, 7)
    for i in range(5):
        y = 2.2 + i * .62
        k.tube([(-.22, y, .18), (-.35, y, .45), (-.22, y, .78), (0, y, .88), (.22, y, .78), (.35, y, .45), (.22, y, .18)], .012, GRAY, 5, flat=.4)
    for x, z in ((-.34, .48), (-.20, .79), (0, .87), (.20, .79), (.34, .48)):
        k.box((.032, 2.52, .006), (x, 3.44, z), GRAY, (0, math.degrees(math.atan2(x, z - .3)), 0), bevel=0)


@parted("string_lights", {"": [0], "__neon": [1, 2, 3, 4]})
def string_lights(k, n):
    """Bulbs between two hooks 13 feet apart; neon for a window: OPEN, BEER, a fish, an arrow. Hangs from the origin."""
    if n == 0:
        pts = [(-2 + i * .25, -.42 * (1 - (i / 8 - 1) ** 2), 0) for i in range(17)]
        k.tube(pts, .005, BLACK, 5)
        for x, y, z in pts[1:-1]:
            k.cyl(.014, .040, (x, y - .022, z), BLACK, sides=8)
            k.ball(.027, (x, y - .062, z), glow("ffc878", 2.6), 9)
        return

    def neon(p, c, r=.009, close=False):
        k.tube([(x, y - .28, .035) for x, y in p], r, glow(c, 3.2), 6, close=close)

    def arc_(cx, cy, r, a, b, m=9):
        return [(cx + math.cos(math.radians(a + (b - a) * i / m)) * r, cy + math.sin(math.radians(a + (b - a) * i / m)) * r) for i in range(m + 1)]
    for x in (-.24, .24):
        rod(k, (x, 0, .01), (x, -.12, .01), .002, ZINC, 4)
    if n < 3:
        t, c, d = (("OPEN", "ff2a3a", "2a8aff"), ("BEER", "ffb020", "ff3a2a"))[n - 1]
        k.cut(k.rounded(.80, .40, .04, 4), .012, (0, -.28, .008), BLACK, bevel=.002)
        neon([(-.27, .165), (.27, .165)] + arc_(.27, .055, .11, 90, 0) + [(.38, -.055)] + arc_(.27, -.055, .11, 0, -90) + [(-.27, -.165)] + arc_(-.27, -.055, .11, -90, -180) + [(-.38, .055)] + arc_(-.27, .055, .11, 180, 90), d, close=True)
        for i, ch in enumerate(t):
            x = -.222 + i * .148
            w, h = .045, .085
            if ch == "O":
                neon([(x + math.cos(TAU * j / 14) * .050, math.sin(TAU * j / 14) * h) for j in range(14)], c, close=True)
            elif ch == "P":
                neon([(x - w, -h), (x - w, h), (x, h)] + arc_(x, h * .5, h * .5, 80, -90, 6) + [(x - w, 0)], c)
            elif ch == "E":
                neon([(x + w, h), (x - w, h), (x - w, -h), (x + w, -h)], c)
                neon([(x - w, 0), (x + w * .6, 0)], c)
            elif ch == "N":
                for a, b in (((-w, -h), (-w, h)), ((-w, h), (w, -h)), ((w, -h), (w, h))):
                    neon([(x + a[0], a[1]), (x + b[0], b[1])], c)
            elif ch == "B":
                neon([(x - w, 0), (x - w, h), (x, h)] + arc_(x, h * .5, h * .5, 80, -90, 5) + [(x - w, 0)], c)
                neon([(x, 0)] + arc_(x, -h * .5, h * .5, 80, -90, 5) + [(x - w, -h), (x - w, 0)], c)
            else:
                neon([(x - w, -h), (x - w, h), (x, h)] + arc_(x, h * .5, h * .5, 80, -90, 5) + [(x - w, 0)], c)
                neon([(x - w * .3, 0), (x + w, -h)], c)
    elif n == 3:
        k.cut(k.rounded(.78, .36, .04, 4), .010, (0, -.28, .006), GLASS, bevel=0)
        o = [(-.32 + .52 * i / 12, .115 * math.sin(math.pi * (i / 12) ** .8)) for i in range(13)]
        neon(o, "ff7a5a")
        neon([(x, -y) for x, y in o], "ff7a5a")
        neon([(.20, 0), (.33, .11), (.29, 0), (.33, -.11), (.20, 0)], "ff7a5a")
        neon(arc_(-.235, .022, .012, 0, 300, 6), "e8f4ff", .006)
        neon(arc_(-.26, 0, .11, -42, 42, 5), "2ad0ff")
        for i in range(3):
            neon(arc_(-.13 + i * .09, 0, .06, -50, 50, 4), "2ad0ff", .007)
    else:
        k.cut(k.rounded(.78, .36, .04, 4), .010, (0, -.28, .006), BLACK, bevel=0)
        neon([(-.34, .045), (.08, .045), (.08, .14), (.33, 0), (.08, -.14), (.08, -.045), (-.34, -.045)], "ffcc20", close=True)
        for i in range(3):
            neon([(-.24 + i * .13, .022), (-.20 + i * .13, 0), (-.24 + i * .13, -.022)], "ff3a8a", .007)


@prop("newsstand")
def newsstand(k, n):
    """A little green house full of papers."""
    m = PAINT.of("1f4a34")
    for s in (-1, 1):
        k.box((.05, 2.2, 1.1), (s * 1.18, 1.10, -.10), m, bevel=.008)
    k.box((2.40, 2.2, .05), (0, 1.10, -.65), m, bevel=.006)
    k.box((2.40, .90, .05), (0, .45, .20), m, bevel=.006)
    k.box((2.44, .05, .50), (0, .92, .26), WOOD, bevel=.008)
    for i in range(6):
        k.box((.34, .70, .012), (-.98 + i * .392, .46, .230), m.shade(1.15), bevel=.004, fine=2)
    k.push((0, 2.24, .12), (7, 0, 0))
    k.box((2.70, .06, 1.75), (0, 0, 0), m.shade(.85), bevel=.012)
    k.box((2.70, .20, .03), (0, -.10, .87), m, bevel=.006)
    k.text("NEWS  MAPS  CANDY", .17, (0, -.10, .888), PAINT.of("e8d8a0"), font=HEAVY, depth=0)
    k.pop()
    for i in range(7):                                                     # papers in piles on the counter
        k.box((.27, .05 + (i % 3) * .025, .36), (-1.02 + i * .34, .945 + (.05 + (i % 3) * .025) / 2, .28), PAPER, (0, k.r.uniform(-4, 4), 0), bevel=.002, prints={"t": "news_%d" % k.r.randrange(4)})
    mags = ["mag_%d" % x for x in range(12)]
    for r in range(3):
        k.box((2.30, .012, .10), (0, 1.22 + r * .32, -.56), WOOD, bevel=0)
        for i in range(10):
            k.box((.19, .26, .008), (-1.02 + i * .227, 1.36 + r * .32, -.575), PAPER, (-9, 0, 0), bevel=0, prints={"f": k.r.choice(mags)}, fine=0 if r < 2 else 2)
    k.box((1.60, .03, .05), (0, 2.10, -.15), glow("fff0d0", 2.0), bevel=.005)


# --------------------------------------------------------------------------------------------- office, station, kitchens
@f_("cubicle", 1)
def cubicle(k, n):
    c = FABRIC.of("6a7480")
    for w, at, a in ((1.60, (0, 0, -.80), 0), (1.60, (-.80, 0, 0), 90)):
        k.push(at, (0, a, 0))
        k.box((w, 1.30, .045), (0, .72, 0), c, bevel=.006)
        k.box((w + .03, .035, .055), (0, 1.385, 0), ZINC, bevel=.006)
        k.box((w, .06, .035), (0, .04, 0), ZINC, bevel=.004)
        k.pop()
    top = Mat("wood", "b8a88a")
    k.box((1.52, .030, .66), (.01, .73, -.44), top, bevel=.006)
    k.box((.62, .030, .84), (-.45, .73, .31), top, bevel=.006)
    k.box((.40, .60, .52), (-.54, .32, .42), PAINT.of("9a9a94"), bevel=.006)
    for y in (.13, .32, .51):
        k.box((.37, .165, .010), (-.54, y, .684), PAINT.of("a8a8a2"), bevel=.003)
        k.box((.10, .012, .014), (-.54, y + .05, .694), CHROME, bevel=.003, fine=2)
    k.box((.03, .70, .58), (.74, .36, -.44), top, bevel=.004)
    k.box((.50, .30, .018), (.20, 1.02, -.62), BLACK, (-4, 0, 0), bevel=.006)
    k.box((.47, .27, .002), (.20, 1.022, -.609), glow("1c3a5a", .7), (-4, 0, 0), bevel=0)
    k.box((.05, .14, .04), (.20, .82, -.64), BLACK, bevel=.004)
    k.box((.22, .010, .16), (.20, .75, -.62), BLACK, bevel=.003)
    k.box((.42, .018, .14), (.20, .755, -.32), BLACK, (3, 0, 0), bevel=.004)
    for r in range(4):
        for i in range(13):
            k.box((.025, .006, .024), (.20 - .188 + i * .0313, .767 + r * .0014, -.273 - r * .030), PLASTIC.of("3a3c40"), bevel=.001, fine=1)
    k.box((.055, .022, .095), (.50, .757, -.32), BLACK, bevel=.010, fine=2)
    k.box((.23, .06, .31), (-.42, .775, -.52), PAPER, (0, 6, 0), bevel=.001, fine=2)
    for i in range(5):
        k.box((.11, .14, .001), (-.55 + i * .17 + k.r.uniform(-.02, .02), 1.14 + (i % 2) * .08, -.776), Mat("paper", ("e8d870", "e8e4dc", "a8d0e0", "e8b0a8", "e8e4dc")[i]), (0, 0, k.r.uniform(-7, 7)), bevel=0, fine=2)


@f_("corkboard", 2)
def corkboard(k, n):
    """Notices; the second is a case being worked on, with string between its pins."""
    k.box((1.40, .95, .014), (0, 0, .010), Mat("cardboard", "b88a58"), bevel=0)
    for s in (-1, 1):
        k.box((1.46, .035, .026), (0, s * .475, .013), WOOD, bevel=.004)
        k.box((.035, .95, .026), (s * .7125, 0, .013), WOOD, bevel=.004)
    pins = []
    for i in range(15):
        x, y = -.56 + (i % 5) * .28 + k.r.uniform(-.03, .03), .29 - (i // 5) * .29 + k.r.uniform(-.03, .03)
        w, h = ((.13, .17), (.17, .12), (.10, .10), (.15, .20))[k.r.randrange(4)]
        a = k.r.uniform(-6, 6)
        k.box((w, h, .0014), (x, y, .0185), Mat("paper", k.r.choice(("e8e4dc", "e8e4dc", "e8d870", "d8c8a8", "b8d0c0"))), (0, 0, a), bevel=0)
        for j in range(4):
            k.box((w * k.r.uniform(.5, .8), .006, .0004), (x, y + h * (.24 - j * .16), .0194), Mat("paper", "5a5a5e"), (0, 0, a), bevel=0, fine=2 if j == 0 else 1)
        if n == 1 and i % 3 == 0:
            k.box((w * .8, h * .5, .0006), (x, y - .01, .0197), Mat("paper", "4a4a4c"), (0, 0, a), bevel=0, fine=2)
        k.ball(.007, (x, y + h * .40, .024), PLASTIC.of(k.r.choice(("d02a20", "2a6ad0", "e0b020"))), 7, fine=2)
        pins.append((x, y + h * .40, .029))
    if n == 1:
        for a, b in ((0, 7), (7, 3), (7, 11), (11, 14), (3, 9), (7, 5), (12, 11)):
            rod(k, pins[a], pins[b], .0014, FABRIC.of("c02a20"), 4)


@f_("evidence_locker", 1)
def evidence_locker(k, n):
    m = PAINT.of("5a6670")
    k.box((1.80, 1.95, .50), (0, .985, -.25), m, bevel=.006)
    sizes = [(3, .30), (3, .30), (3, .30), (2, .45), (2, .45)]
    y = 1.93
    c = 0
    for cols, h in sizes:
        w = 1.76 / cols
        for i in range(cols):
            c += 1
            x = -.88 + w * (i + .5)
            k.box((w - .014, h - .014, .016), (x, y - h / 2, .006), m.shade(1.1), bevel=.004)
            k.box((.045, .07, .022), (x + w * .36, y - h / 2, .022), CHROME, bevel=.004)
            k.box((.05, .026, .002), (x - w * .30, y - h / 2 + .06, .0148), PAPER, bevel=0, fine=2)
            k.text("%02d" % c, .020, (x - w * .30, y - h / 2 + .06, .0162), BLACK, font=HEAVY, depth=0, fine=1)
        y -= h
    k.box((1.80, .10, .03), (0, 2.01, -.015), BLACK, bevel=.004)
    k.text("EVIDENCE", .070, (0, 2.01, .001), WHITE, font=HEAVY, depth=0, fine=2)


@f_("cell_bunk", 1)
def cell_bunk(k, n):
    """A steel shelf with a thin mattress; the steel toilet and sink in one, beside it."""
    k.box((1.95, .06, .72), (0, .46, 0), STEEL, bevel=.006)
    for x in (-.85, 0, .85):
        k.cut([(-.33, .20), (.33, .20), (-.33, -.20)], .02, (x, .24, 0), STEEL, (0, 90, 0), bevel=0)
    k.soft((1.86, .09, .66), (0, .535, 0), VINYL.of("2f4a6a"), puff=.10, round_=.25)
    k.soft((.34, .10, .48), (-.72, .62, 0), VINYL.of("2f4a6a"), puff=.3, round_=.4)
    k.push((1.42, 0, -.08))
    k.box((.36, 1.05, .34), (0, .525, -.10), STEEL, bevel=.012)
    k.lathe([(.05, -.08), (.13, -.02), (.155, 0), (.145, 0), (.05, -.065), (0, -.07)], (0, 1.055, -.06), STEEL, sides=22)
    k.cyl(.013, .05, (0, 1.07, -.23), CHROME, sides=10)
    k.lathe([(.12, 0), (.16, .08), (.19, .40), (.20, .42), (.15, .42), (.13, .34), (.05, .24), (0, .23)], (0, 0, .22), STEEL, sides=26)
    k.cyl(.018, .012, (.10, .78, .074), CHROME, (90, 0, 0), sides=12, fine=2)
    k.pop()


@f_("doormat", 3)
def doormat(k, n):
    c = ("8a6a40", "2a2c2e", "5a3a2a")[n]
    k.box((.75, .018, .45), (0, .009, 0), Mat("fabric", c), bevel=.004)
    k.box((.71, .002, .41), (0, .0185, 0), Mat("fabric", c).shade(1.15), bevel=0)
    t = ("WELCOME", "WIPE YOUR FEET", "GO AWAY")[n]
    k.text(t, (.115, .072, .115)[n], (0, .0197, .0), BLACK if n != 1 else WHITE, (-90, 0, 0), font=HEAVY, depth=0)


@f_("coffee_station", 1)
def coffee_station(k, n):
    """An office's coffee: the machine and its pot, cups, sugar, the note nobody reads. Stands on a counter."""
    k.box((.22, .04, .30), (-.25, .02, 0), BLACK, bevel=.012)
    k.box((.22, .34, .11), (-.25, .19, -.095), BLACK, bevel=.012)
    k.box((.22, .10, .29), (-.25, .33, -.005), BLACK, bevel=.015)
    k.box((.10, .035, .002), (-.25, .335, .141), glow("20c0e0", 1.0), bevel=0, fine=2)
    k.lathe([(0, .002), (.065, .002), (.078, .03), (.078, .08), (.055, .125), (.058, .14), (.052, .14), (.049, .125), (.072, .08), (.072, .03), (.06, .008), (0, .008)], (-.25, .042, .055), GLASS, sides=22)
    k.lathe([(0, 0), (.062, 0), (.071, .025), (.071, .055), (0, .055)], (-.25, .050, .055), PLASTIC.of("1c0e06"), sides=18)
    k.tube([(-.25, .165, .115), (-.25, .16, .165), (-.25, .08, .165), (-.25, .075, .135)], .008, BLACK, 7)
    for i in range(3):
        k.lathe([(0, 0), (.028, 0), (.038, .09 ), (.040, .092), (.036, .092), (.026, .004), (0, .004)], (.02 + i * .085, 0, .06 - (i % 2) * .05), PAPER, sides=16)
    for i in range(6):
        k.lathe([(.034, 0), (.0385, .012), (.040, .014)], (.02, .080 + i * .012, .06), PAPER, sides=14, fine=2)
    k.lathe([(0, 0), (.04, 0), (.042, .11), (.030, .125), (0, .13)], (.26, 0, -.05), GLASS, sides=16)
    k.lathe([(0, 0), (.037, 0), (.038, .075), (0, .08)], (.26, .004, -.05), WHITE, sides=14)
    k.box((.11, .05, .07), (.32, .025, .08), CARD, bevel=.002, prints={"f": "tea"})
    k.push((.07, .24, -.135), (0, 0, -3))
    k.box((.16, .11, .001), (0, 0, 0), Mat("paper", "e8d870"), bevel=0)
    for i, t in enumerate(("YOUR MOTHER", "DOES NOT", "WORK HERE")):
        k.text(t, .022, (0, .030 - i * .030, .001), BLACK, font=HEAVY, depth=0, fine=2)
    k.pop()


@f_("fish_counter", 1)
def fish_counter(k, n):
    """Ice, and what came off the boats this morning. The customer stands toward +z."""
    k.box((2.40, .80, .90), (0, .40, 0), STEEL, bevel=.010)
    k.box((2.36, .55, .012), (0, .40, .456), PAINT.of("e4e8e8"), bevel=.004)
    k.text("PIER 9 FISH CO", .20, (0, .42, .4635), PAINT.of("1f4a86"), font=HEAVY, depth=0)
    k.push((0, .86, .02), (9, 0, 0))
    for s in (-1, 1):
        k.box((.03, .16, .92), (s * 1.185, .02, 0), STEEL, bevel=.004)
        k.box((2.40, .16, .03), (0, .02, s * .45), STEEL, bevel=.004)
    k.soft((2.34, .10, .88), (0, .03, 0), Mat("concrete", "dfe8ec"), puff=.12, round_=.2, rough=.018, n=16)
    kinds = (("c8c4c0", "8a8e92", .52, 0), ("e07a50", "b0563a", .40, 1), ("d8b8a8", "a83a30", .30, 0), ("7a7a62", "4a4a3a", .44, 0))
    x = -1.05
    for q, (belly, back, l, fil) in enumerate(kinds):
        for i in range(4 if not fil else 6):
            k.push((x + (i % 2) * .045 if not fil else x + (i // 3) * .24, .095, -.27 + (i * .175 if not fil else (i % 3) * .24)), (0, 8 * (-1) ** i, 0))
            if fil:
                k.soft((.20, .035, .13), (0, 0, 0), Mat("leather", belly), puff=.3, round_=.35, n=6)
                for j in range(4):
                    k.box((.003, .002, .10), (-.06 + j * .04, .0185, 0), Mat("leather", "f0b090"), (0, 25, 0), bevel=0, fine=1)
            else:
                k.push((l / 2, 0, 0), (0, 0, 90))
                k.lathe([(0, 0), (.022, .02), (.040, .10), (.046, .20), (.034, .34), (.013, l - .06), (.012, l - .03), (0, l - .028)], (0, 0, 0), Mat("leather", back), sides=12)
                k.lathe([(0, .004), (.0225, .022), (.0405, .10), (.0465, .20), (.0345, .34)], (0, 0, 0), Mat("leather", belly), (0, 0, 0), sides=6, arc=150, fine=2)
                k.pop()
                k.cut([(0, .010), (-.065, .055), (-.045, 0), (-.065, -.055), (0, -.010)], .006, (-l / 2 + .035, 0, 0), Mat("leather", back), (90, 0, 0), bevel=0)
                k.ball(.006, (l / 2 - .045, .024, .012), BLACK, 6, fine=2)
            k.pop()
        k.box((.13, .09, .003), (x + .12, .17, .36), PAPER, (-15, 0, 0), bevel=0)
        k.text(("$14.99", "$22.99", "$18.99", "$11.99")[q], .034, (x + .12, .162, .3645), RED, (-15, 0, 0), font=HEAVY, depth=0, fine=2)
        k.text(("COD", "SALMON", "ROCKFISH", "FLOUNDER")[q], .020, (x + .12, .195, .3555), BLACK, (-15, 0, 0), font=HEAVY, depth=0, fine=2)
        x += .60
    k.pop()
