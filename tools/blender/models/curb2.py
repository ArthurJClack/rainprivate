"""More of what stands at the curb, on walls and on roofs. Front = +z here, y = 0 the ground; on a wall z = 0 is the wall."""
import math

from kit import CAST, CHROME, CONCRETE, FABRIC, GLASS, PAINT, PAPER, PLASTIC, RAW, RUBBER, RUST, STEEL, WOOD, ZINC, Mat, glow
from .guns import HOLE
from .outside import OLD, YELLOW
from .rough import WHITE
from .shops import BLACK, RED
from .land import kinds
from .street import prop
from .tools import BRASS, HEAVY, SANS, TAU, rod

HAND = "C:/Windows/Fonts/comicbd.ttf"
GAS = PAINT.of("8a9088")


@prop("couch_curb", 1)
def couch_curb(k, n):
    """FREE. Works."""
    c = FABRIC.of("7a5a34")
    k.box((2.05, .22, .82), (0, .22, 0), c.shade(.8), bevel=.03)
    for s in (-1, 1):
        k.soft((.24, .50, .86), (s * .94, .42, 0), c, puff=.18, round_=.45, n=7)
        for z in (-.32, .32):
            k.cyl(.025, .12, (s * .90, .055, z), WOOD.of("3a2818"), sides=8, r2=.018)
        k.soft((.80, .17, .66), (s * .40, .42, .08), c.shade(1.12), (0, s * 1.5, s * 1), puff=.22, round_=.4, n=8)
    k.soft((.82, .46, .20), (-.41, .68, -.27), c.shade(1.05), (-10, 0, 0), puff=.25, round_=.4, n=8)
    k.soft((.82, .46, .20), (.46, .60, -.20), c.shade(1.0), (-34, 6, 8), puff=.25, round_=.4, n=8)
    k.box((2.0, .55, .10), (0, .55, -.38), c.shade(.75), bevel=.03)
    k.box((.42, .30, .006), (-.38, .60, .02), PAPER.of("b08a54"), (-26, 4, 0), bevel=0)
    k.push((-.38, .60, .02), (-26, 4, 0))
    k.text("FREE", .12, (0, .07, .0045), BLACK, font=HAND, depth=0, res=1)
    k.text("no bugs", .050, (0, -.045, .0045), BLACK, font=HAND, depth=0, res=1, fine=1)
    k.pop()
    k.cut([(-.10, -.02), (-.02, .05), (.09, .03), (.12, -.04), (.01, -.06)], .004, (.55, .513, .18), PAPER.of("e8dcc0"), (-90, 0, 0), bevel=0, fine=1)
    for i in range(3):
        k.tube([(.50 + i * .05, .512, .17), (.51 + i * .05, .55, .19 + i * .01), (.53 + i * .05, .53, .22)], .003, STEEL, 4, fine=1)
    k.push((.94, .67, .16), (0, 24, 0))
    k.lathe([(0, 0), (.036, 0), (.040, .09), (.037, .09), (.034, .004), (0, .004)], (0, 0, 0), PAPER.of("e8e4d8"), sides=14)
    k.pop()


@kinds("cellar_hatch", "", "__open")
def cellar_hatch(k, n):
    """Steel doors in the sidewalk; the second one is open, and a long way down."""
    steel = Mat("steel", "7a7c78")
    if n == 0:
        k.box((1.5, .03, 1.5), (0, .012, 0), CAST, bevel=.006)
        for s in (-1, 1):
            k.box((.70, .012, 1.42), (s * .357, .032, 0), steel, bevel=.003)
            for i in range(9):
                for j in range(5):
                    k.box((.050, .005, .012), (s * .357 - .26 + j * .13, .040, -.62 + i * .155), steel.shade(1.15), (0, 45 if (i + j) % 2 else -45, 0), bevel=0, fine=1)
            k.box((.11, .010, .035), (s * .08, .042, .52), CAST, bevel=.004, fine=1)
            for z in (-.5, .5):
                k.cyl(.012, .14, (s * .722, .036, z), CAST, (90, 0, 0), sides=8, bevel=0, fine=1)
    else:
        for s in (-1, 1):
            k.box((.05, .05, 1.5), (s * .725, .02, 0), CAST, bevel=.006)
            k.box((1.5, .05, .05), (0, .02, s * .725), CAST, bevel=.006)
            k.push((s * .735, .04, 0), (0, 0, s * 82))
            k.box((.70, .012, 1.42), (s * .35, 0, 0), steel, bevel=.003)
            k.box((.60, .03, .03), (s * .35, -.02 * s, .4), CAST, bevel=.003)
            k.pop()
        k.box((1.40, .004, 1.40), (0, .004, 0), HOLE, bevel=0)
        for i in range(4):
            k.box((1.1, .006, .16), (0, .008, .50 - i * .27), Mat("concrete", "4a4a48").shade(.8 - i * .2), bevel=0)
        for s in (-1, 1):
            rod(k, (s * .70, .02, .68), (s * .70, .85, .68), .012, YELLOW, 7)
        k.tube([(-.70, .83, .68), (-.35, .74, .70), (0, .72, .70), (.35, .74, .70), (.70, .83, .68)], .007, STEEL, 5)
        k.box((.28, .18, .004), (0, .66, .705), YELLOW, bevel=0)
        k.text("WATCH IT", .045, (0, .66, .7075), BLACK, font=HEAVY, depth=0, res=1)


def gas_one(k, x, y=.62):
    k.soft((.23, .26, .16), (x, y, .17), GAS, puff=.10, round_=.35, n=6)
    k.box((.20, .10, .12), (x, y + .16, .17), GAS, bevel=.02)
    k.box((.15, .07, .012), (x, y + .165, .234), GLASS, bevel=.004, fine=1)
    k.pane(.13, .05, (x, y + .165, .2315), "gas_dial", fine=1)
    for s in (-1, 1):
        k.tube([(x + s * .07, y + .21, .17), (x + s * .07, y + .30, .17), (x + s * .13, y + .30, .17)], .017, GAS.shade(.9), 8)
        k.cyl(.026, .03, (x + s * .07, y + .24, .17), CAST, sides=6, bevel=0, fine=1)


@kinds("gas_meter", "", "__bank")
def gas_meter(k, n):
    """One, and a bank of six. Clicks at night."""
    many = (1, 4)[n]
    w = many * .34
    for i in range(many):
        x = (i - (many - 1) / 2) * .34
        gas_one(k, x)
        k.lathe([(0, -.03), (.052, -.025), (.056, 0), (.030, .02), (.018, .05), (0, .05)], (x - .13, .48, .17), CAST, (90, 0, 0), sides=14, fine=1)
        k.tube([(x - .13, 0, .17), (x - .13, .92, .17)], .017, GAS.shade(.85), 8)
        k.box((.05, .015, .02), (x - .13, .24, .195), YELLOW, (0, 0, 90 if i != 2 else 0), bevel=.004)
        k.box((.05, .035, .002), (x + .03, .60, .256), (YELLOW, RED, PAPER, YELLOW)[i], bevel=0, fine=1)
    k.tube([(-w / 2 - .12, .10, .17), (w / 2 + .12, .10, .17)], .026, GAS.shade(.8), 9)
    k.tube([(w / 2 + .12, 0, .17), (w / 2 + .12, .10, .17)], .026, GAS.shade(.8), 9)
    for s in (-1, 1):
        k.box((.03, .30, .16), (s * w / 2, .80, .08), CAST, bevel=.003, fine=1)
        rod(k, (s * (w / 2 + .22), 0, .42), (s * (w / 2 + .22), .92, .42), .045, YELLOW, 12)


@kinds("power_meter", "", "__bank")
def power_meter(k, n):
    """On the wall: one house, or the whole building."""
    cols, rows = ((1, 1), (4, 2))[n]
    w, h = cols * .26 + .06, rows * .36 + .10
    y0 = 1.05
    if n:
        k.box((w, h + .20, .11), (0, y0 + h / 2, .055), GAS.of("8c9290"), bevel=.008)
        k.box((w, .05, .15), (0, y0 + h + .12, .07), GAS.of("8c9290").shade(.8), bevel=.006)
    for i in range(cols):
        for j in range(rows):
            x, y = (i - (cols - 1) / 2) * .26, y0 + .22 + j * .36
            if not n:
                k.box((.22, .36, .10), (x, y - .03, .05), GAS.of("8c9290"), bevel=.008)
            k.cyl(.084, .03, (x, y + .03, .11), STEEL, (90, 0, 0), sides=20)
            k.pane(.10, .05, (x, y + .05, .1265), "meter_lcd", shine=.8)
            k.lathe([(.074, 0), (.074, .055), (.055, .078), (0, .084)], (x, y + .03, .125), GLASS, (90, 0, 0), sides=18)
            k.box((.045, .020, .003), (x, y - .115, .1115 if n else .1015), PAPER, bevel=0, fine=1)
            k.box((.012, .02, .012), (x + .07, y - .10, .115 if n else .105), RED, bevel=.002, fine=1)
    low = y0 + (h + .10 if n else .34)
    k.cyl(.030, 3.45 - low, (0, (3.45 + low) / 2, .05), ZINC, sides=10)
    k.cyl(.022, y0, (.06, y0 / 2, .035), ZINC, sides=9)
    for y in (.4, 2.2, 3.0):
        k.box((.11, .03, .012), (.06 if y < 1 else 0, y, .012), ZINC, bevel=.002, fine=1)
    k.tube([(0, 3.42, .05), (0, 3.52, .08), (0, 3.50, .17)], [.032, .036, .040], CAST, 9)


@prop("public_toilet", 1)
def public_toilet(k, n):
    """Cost the city four hundred thousand dollars. Closed for cleaning."""
    c = PAINT.of("2c4a44")
    m = (32, 20, 12)[k.lod]
    k.box((2.2, .12, 3.2), (0, .06, 0), CONCRETE, bevel=.02)
    k.loft([[(math.copysign(abs(math.cos(a)) ** .45, math.cos(a)) * 1.02 * s, y, math.copysign(abs(math.sin(a)) ** .45, math.sin(a)) * 1.50 * s) for a in [TAU * i / m for i in range(m)]][::-1] for y, s in ((.12, 1), (2.45, 1))], c, angle=50)
    k.loft([[(math.copysign(abs(math.cos(a)) ** .45, math.cos(a)) * 1.02 * s, y, math.copysign(abs(math.sin(a)) ** .45, math.sin(a)) * 1.50 * s) for a in [TAU * i / m for i in range(m)]][::-1] for y, s in ((2.45, 1.06), (2.56, 1.08), (2.66, .98), (2.72, .5))], CAST, angle=50)
    for i in range(13):                                       # slats you can see feet through
        for s in (-1, 1):
            k.box((.012, 1.5, .05), (s * 1.026, 1.35, -.9 + i * .15), STEEL, bevel=.003, fine=2 if i % 2 else 1)
    k.box((.95, 2.05, .04), (-.12, 1.16, 1.505), STEEL, bevel=.01)
    k.box((.87, 1.97, .02), (-.12, 1.16, 1.522), Mat("steel", "b4b8b8"), bevel=.005)
    k.box((.05, .34, .05), (.24, 1.10, 1.56), CHROME, bevel=.015)
    k.box((.24, .52, .03), (.66, 1.35, 1.50), BLACK, bevel=.01)
    k.box((.18, .09, .004), (.66, 1.52, 1.517), glow("ff4030", 2.2), bevel=0)
    k.text("OCCUPIED", .030, (.66, 1.52, 1.5205), WHITE, font=HEAVY, depth=0, res=1, fine=1)
    k.cyl(.035, .02, (.66, 1.36, 1.52), CHROME, (90, 0, 0), sides=16, fine=1)
    k.pane(.15, .15, (.66, 1.20, 1.5165), "restroom", fine=1)
    k.text("RESTROOM", .19, (0, 2.29, 1.52), WHITE, font=HEAVY, depth=0, res=1, width=1.25)
    k.box((.50, .32, .004), (-.12, 1.50, 1.535), YELLOW, (0, 0, -4), bevel=0)
    k.push((-.12, 1.50, 1.5375), (0, 0, -4))
    k.text("CLOSED FOR", .055, (0, .06, 0), BLACK, font=HEAVY, depth=0, res=1)
    k.text("CLEANING", .075, (0, -.04, 0), BLACK, font=HEAVY, depth=0, res=1)
    k.text("since March", .040, (.05, -.12, 0), RED, font=HAND, depth=0, res=1, fine=1)
    k.pop()
    k.box((.35, .05, .35), (.4, 2.76, -.5), CAST, bevel=.01)
    k.tube([(.4, 2.76, -.5), (.4, 3.15, -.5)], .05, CAST, 10)


@prop("chess_table", 1)
def chess_table(k, n):
    """Two old men and a clock, until dark."""
    k.cyl(.10, .72, (0, .36, 0), CONCRETE, sides=16)
    k.cyl(.26, .05, (0, .025, 0), CONCRETE, sides=20)
    k.box((.80, .07, .80), (0, .745, 0), CONCRETE.shade(1.1), bevel=.02)
    for i in range(8):
        for j in range(8):
            if (i + j) % 2:
                k.box((.060, .003, .060), (-.21 + i * .060, .7815, -.21 + j * .060), Mat("tile", "2c2c2a"), bevel=0)
    for s in (-1, 1):
        for z in (0,):
            k.cyl(.17, .06, (s * .78, .46, z), CONCRETE.shade(1.05), sides=20)
            k.cyl(.07, .43, (s * .78, .215, z), CONCRETE, sides=12)
    def man(x, z, h, c):
        k.lathe([(0, 0), (.018, 0), (.019, .008), (.009, .018), (.007, h * .6), (.013, h * .68), (.008, h * .74), (.013, h * .88), (0, h)], (x, .783, z), c, sides=10, fine=1)
    w, b = PLASTIC.of("e8e0c8"), PLASTIC.of("2a221c")
    for i, (a, j, h, c) in enumerate(((0, 0, .055, w), (1, 2, .04, w), (3, 3, .04, w), (4, 1, .075, w), (6, 1, .04, w), (7, 0, .055, w), (2, 4, .04, b), (3, 5, .05, b), (4, 7, .078, b), (5, 5, .04, b), (7, 6, .04, b), (0, 6, .04, b), (5, 6, .06, b))):
        man(-.21 + a * .06, -.21 + j * .06, h, c)
    k.box((.17, .085, .05), (.32, .825, 0), WOOD.of("5a3420"), (0, 90, 0), bevel=.008)
    for s in (-1, 1):
        k.cyl(.030, .004, (.293, .828, s * .040), WHITE, (0, 0, 90), sides=16, fine=1)
    k.text("G.T. 1998", .04, (0, .745, .4005), HOLE, font=SANS, depth=0, res=1, fine=1)


@prop("satellite_big", 1)
def satellite_big(k, n):
    """Pointed at something. Nobody remembers what."""
    k.cyl(.12, 1.3, (0, .65, 0), STEEL, sides=14)
    k.box((.7, .06, .7), (0, .03, 0), CONCRETE, bevel=.01)
    k.push((0, 1.45, .05), (-42, 0, 0))
    k.lathe([(0, -.22), (.35, -.19), (.75, -.07), (1.05, .10), (1.07, .10), (1.07, .08), (.76, -.10), (.36, -.23), (0, -.26)], (0, 0, .25), Mat("paint", "d8d8d2"), (90, 0, 0), sides=30)
    for i in range(3):
        a = TAU * i / 3 + .5
        rod(k, (math.cos(a) * 1.0, math.sin(a) * 1.0, .34), (0, 0, 1.05), .014, STEEL, 6)
    k.cyl(.06, .20, (0, 0, 1.05), CAST, (90, 0, 0), sides=12)
    for i in range(8):
        a = TAU * i / 8
        rod(k, (0, 0, -.02), (math.cos(a) * .85, math.sin(a) * .85, .20), .012, STEEL, 5, fine=1)
    k.box((.26, .30, .26), (0, 0, -.08), CAST, bevel=.02)
    k.pop()
    k.tube([(.05, 1.2, -.1), (.14, .6, -.12), (.18, .05, -.15), (.6, .02, -.3)], .012, RUBBER, 6)


@prop("cell_antenna", 1)
def cell_antenna(k, n):
    """Three panels, a cabinet and a lease."""
    for i in range(3):
        a = TAU * i / 3
        rod(k, (math.cos(a) * .85, 0, math.sin(a) * .85), (0, 1.5, 0), .035, ZINC, 8)
        k.box((.35, .20, .35), (math.cos(a) * .85, .10, math.sin(a) * .85), CONCRETE, (0, -math.degrees(a), 0), bevel=.01)
        k.push((0, 0, 0), (0, i * 120, 0))
        rod(k, (0, 3.0, 0), (0, 3.0, .62), .022, ZINC, 7)
        rod(k, (0, 4.2, 0), (0, 4.2, .62), .022, ZINC, 7)
        rod(k, (0, 2.8, .62), (0, 4.45, .62), .030, ZINC, 8)
        k.box((.30, 1.75, .13), (0, 3.62, .74), PLASTIC.of("d4d4ce"), (3, 0, 0), bevel=.03)
        for x in (-.08, 0, .08):
            k.tube([(x, 2.74, .74), (x, 2.60, .72), (x * .5, 2.55, .35), (0, 2.45, .07), (0, .9, .06)], .010, RUBBER, 5, fine=1)
        k.pop()
    rod(k, (0, 0, 0), (0, 4.7, 0), .055, ZINC, 12)
    rod(k, (0, 4.7, 0), (0, 5.5, 0), .010, STEEL, 5)
    k.box((.55, 1.15, .45), (-1.35, .62, -.3), GAS.of("a4a8a2"), bevel=.02)
    k.box((.47, 1.02, .012), (-1.35, .62, -.07), GAS.of("a4a8a2").shade(.92), bevel=.005)
    for i in range(6):
        k.box((.30, .012, .010), (-1.35, .90 + i * .03, -.062), HOLE, bevel=0, fine=1)
    k.pane(.18, .13, (-1.35, .55, -.0625), "danger")
    k.tube([(-1.10, .12, -.3), (-.6, .06, -.2), (0, .06, 0)], .030, RUBBER, 7)


@prop("sharps_bin", 1)
def sharps_bin(k, n):
    """Better here than there."""
    k.cyl(.035, 1.15, (0, .575, -.05), STEEL, sides=10)
    k.box((.32, .42, .24), (0, .98, .02), RED.of("c02a1c"), bevel=.02)
    k.box((.34, .10, .26), (0, 1.22, .02), RED.of("c02a1c").shade(.8), (8, 0, 0), bevel=.02)
    k.box((.16, .045, .012), (0, 1.215, .152), HOLE, (8, 0, 0), bevel=0)
    k.box((.26, .27, .003), (0, .96, .1415), WHITE, bevel=0)
    k.text("SHARPS", .055, (0, 1.05, .1435), RED, font=HEAVY, depth=0, res=1)
    for i in range(3):
        k.push((0, .95, .1435), (0, 0, i * 120))
        k.tube([(math.cos(a) * .026, .030 + math.sin(a) * .026, 0) for a in [-.9 + j * .5 for j in range(11)]], .0045, BLACK, 4, fine=1)
        k.pop()
    k.text("No judging.", .028, (0, .865, .1435), BLACK, font=HAND, depth=0, res=1, fine=1)
    k.cyl(.012, .02, (.12, .82, .145), BRASS, (90, 0, 0), sides=10, fine=1)


@prop("seesaw", 1)
def seesaw(k, n):
    """One end is always up."""
    for s in (-1, 1):
        rod(k, (s * .22, 0, -.22), (s * .10, .55, 0), .025, PAINT.of("1c5a8a"), 8)
        rod(k, (s * .22, 0, .22), (s * .10, .55, 0), .025, PAINT.of("1c5a8a"), 8)
    k.cyl(.03, .34, (0, .56, 0), STEEL, (0, 0, 90), sides=12)
    k.push((0, .60, 0), (13, 0, 0))
    k.box((.24, .05, 3.3), (0, 0, 0), WOOD.of("a8703c"), bevel=.012)
    for s in (-1, 1):
        k.box((.32, .035, .40), (0, .04, s * 1.42), (RED, YELLOW)[s > 0], bevel=.012)
        k.tube([(-.11, .02, s * 1.08), (-.11, .26, s * 1.08), (.11, .26, s * 1.08), (.11, .02, s * 1.08)], .014, STEEL, 7)
    k.pop()


@kinds("chalk_art", "", "__sun")
def chalk_art(k, n):
    """On the sidewalk until it rains. So: until Tuesday."""
    q = k.r
    def line(pts, c, r=.012):
        k.tube([(x, .002, z) for x, z in pts], r, Mat("paint", c, wear=0), 4, flat=.12)
    if n == 0:
        for i in range(9):                                    # hopscotch
            two = i in (2, 5)
            z = .9 - i * .32 if not two else .9 - i * .32
            for x in ((-.16, .16) if two else (0,)):
                line([(x - .15, z - .15), (x + .15, z - .15), (x + .15, z + .15), (x - .15, z + .15), (x - .15, z - .15)], ("e8e4dc", "e8a0b8", "a0c8e8")[i % 3], .009)
                k.text(str(i + 1), .15, (x, .0045, z), Mat("paint", "e8e4dc", wear=0), (-90, 0, 0), font=HAND, depth=0, res=1)
    else:
        line([(math.cos(a) * .42, math.sin(a) * .42) for a in [TAU * i / 24 for i in range(25)]], "e8c83a", .016)
        for i in range(12):
            a = TAU * i / 12
            line([(math.cos(a) * .50, math.sin(a) * .50), (math.cos(a + .05) * (.70 + .06 * (i % 2)), math.sin(a + .05) * (.70 + .06 * (i % 2)))], "e8a03a", .014)
        for s in (-1, 1):
            line([(s * .15, -.16), (s * .15, -.05)], "3a7ac8", .018)
        line([(math.cos(a) * .24, math.sin(a) * .22) for a in [.35 + i * .25 for i in range(11)]], "d84a6a", .016)
        k.text("COME BACK SUN", .15, (0, .0045, 1.0), Mat("paint", "e8a0b8", wear=0), (-90, 0, 0), font=HAND, depth=0, res=1)
        for i, c in enumerate(("e8a0b8", "a0c8e8", "e8e4dc")):
            k.cyl(.012, .07, (.62 + i * .06, .012, .78 + i * .04), Mat("paint", c, wear=0), (90, i * 50, 0), sides=8)
