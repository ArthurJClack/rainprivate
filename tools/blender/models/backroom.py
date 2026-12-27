"""What hangs and stands about in basements, back rooms and attics (data/interiors/decor.json). What hangs on a wall: origin at the
middle of its back, front +z. What leans on one or stands before it: origin on the floor in the middle."""
import math

from kit import CARD, CARPET, CAST, CERAMIC, CHROME, FABRIC, GLASS, PAPER, PLASTIC, RAW, RUBBER, RUST, STEEL, WOOD, ZINC, Mat, glow
from .house import f_
from .rough import WHITE
from .tools import BRASS, TAU, rod

BLACK = PLASTIC.of("17181a")
COPPER = Mat("chrome", "b8683a")
RED = Mat("paint", "a82a20")
GREY = Mat("paint", "8a8f92")
TINS = ("c8c4b8", "3a6a8a", "a8402e", "d8b04a", "4a6a4a", "e4e0d4", "5a4a6a")


def clamp(k, x, y, r, z):
    """Holds a pipe that runs along x to the wall."""
    k.tube([(x, y + math.cos(a) * (r + .004), z + math.sin(a) * (r + .004)) for a in [TAU * i / 12 for i in range(12)]], .004, ZINC, 5, close=True, fine=1)
    k.box((.022, .05, z), (x, y, z / 2), ZINC, bevel=.001, fine=1)


def wheel(k, x, y, z, r, mat=RED):
    """The wheel of a valve, seen from the front, on its stem from the pipe."""
    rod(k, (x, y, z), (x, y, z + .10), .007, BRASS, 8)
    k.tube([(x + math.cos(a) * r, y + math.sin(a) * r, z + .10) for a in [TAU * i / 20 for i in range(20)]], .007, mat, 8, close=True)
    for i in range(4):
        a = TAU * i / 4 + .4
        rod(k, (x, y, z + .10), (x + math.cos(a) * r, y + math.sin(a) * r, z + .10), .0045, mat, 6)
    k.ball(.012, (x, y, z + .10), mat, 10)


def gauge(k, x, y, z, r=.042):
    k.cyl(r, .028, (x, y, z), CAST, (90, 0, 0), sides=22, bevel=.004)
    k.cyl(r * .86, .002, (x, y, z + .0145), WHITE, (90, 0, 0), sides=22, bevel=0)
    for i in range(9):
        a = math.radians(-40 + i * 32.5)
        k.box((.0025, .008, .001), (x + math.cos(a) * r * .68, y + math.sin(a) * r * .68, z + .016), BLACK, (0, 0, math.degrees(a) - 90), bevel=0, fine=2)
    a = math.radians(k.r.uniform(10, 160))
    k.box((.003, r * .75, .001), (x + math.cos(a) * r * .3, y + math.sin(a) * r * .3, z + .0165), RED, (0, 0, math.degrees(a) - 90), bevel=0, fine=1)


def tin(k, x, y, z, r, h, color, fine=0, open_=False):
    """A can of paint, some of it run down the side."""
    c = Mat("paint", color)
    k.cyl(r, h, (x, y + h / 2, z), ZINC, sides=20, bevel=.002, fine=fine)
    k.cyl(r * 1.006, h * .62, (x, y + h * .46, z), PAPER.of(color), sides=20, bevel=0, fine=fine)
    k.tube([(x + math.cos(a) * r, y + h, z + math.sin(a) * r) for a in [TAU * i / 18 for i in range(18)]], .003, ZINC, 5, close=True, fine=1)
    if open_:
        k.cyl(r * .93, .002, (x, y + h - .010, z), c, sides=20, bevel=0, fine=fine)
        k.box((.014, h * .5, .004), (x + r * .3, y + h * .76, z + r * .965), c, bevel=.0015, fine=1)
    else:
        k.cyl(r * .90, .003, (x, y + h - .002, z), STEEL, sides=20, bevel=0, fine=1)
    k.tube([(x - r, y + h * .86, z), (x - r * .8, y + h * .62, z + r * .75), (x, y + h * .52, z + r * 1.06), (x + r * .8, y + h * .62, z + r * .75), (x + r, y + h * .86, z)], .0018, STEEL, 4, fine=1)


# --------------------------------------------------------------------------------------------------------------- on the wall
@f_("pipe_wall", 4)
def pipe_wall(k, n):
    """Pipes along the wall, with what one turns and reads: heating, gas, water, one that leaks."""
    if n == 0:
        for y, r, m in ((.16, .036, Mat("paint", "8a2f22")), (.02, .036, Mat("paint", "d8d2c2")), (-.12, .020, COPPER)):
            k.cyl(r, 1.52, (0, y, .075), m, (0, 0, 90), sides=16)
            for x in (-.60, .58):
                clamp(k, x, y, r, .075)
        for x, y in ((-.22, .16), (.20, .02)):
            k.ball(.052, (x, y, .075), CAST, 14, squash=(1.15, 1, 1))
            wheel(k, x, y, .10, .058, RED if y > .1 else Mat("paint", "2a5a8a"))
        rod(k, (.42, .16, .075), (.42, .235, .075), .010, BRASS, 8)
        gauge(k, .42, .275, .075)
    elif n == 1:
        y_ = Mat("paint", "d8a628")
        k.cyl(.028, 1.52, (0, .06, .07), y_, (0, 0, 90), sides=16)
        for x in (-.66, .66):
            clamp(k, x, .06, .028, .07)
        for x in (-.34, .10):
            k.cyl(.036, .06, (x, .06, .07), CAST, (0, 0, 90), sides=8, bevel=.004)
            k.tube([(x, .06, .07), (x, -.05, .07), (x + .05, -.09, .07)], .020, y_, 10)
            k.box((.21, .26, .13), (x + .13, -.21, .075), GREY, bevel=.03)
            k.cyl(.055, .03, (x + .13, -.18, .145), GREY.shade(.8), (90, 0, 0), sides=20, bevel=.004)
            k.cyl(.045, .002, (x + .13, -.18, .161), WHITE, (90, 0, 0), sides=20, bevel=0)
            for i in range(4):
                k.cyl(.0085, .001, (x + .100 + i * .020, -.165, .1625), BLACK, (90, 0, 0), sides=8, bevel=0, fine=2)
            k.box((.05, .022, .012), (x, .115, .10), RED, (0, 0, 20), bevel=.002)
    elif n == 2:
        for i in range(4):
            y, m = .20 - i * .095, COPPER if i % 2 else COPPER.shade(.8)
            end = .76 - i * .11
            k.tube([(-.76, y, .05), (end - .05, y, .05), (end, y - .04, .05), (end, -.36, .05), (end, -.40, .0)], .0135, m, 10)
            for x in (-.62, -.05):
                clamp(k, x, y, .0135, .05)
            k.box((.034, .026, .034), (-.36 + i * .07, y, .05), BRASS, bevel=.004)
            k.box((.075, .011, .010), (-.34 + i * .07, y, .082), RED if i % 2 else Mat("paint", "2a5a8a"), (0, 0, (0, 90, 0, 0)[i]), bevel=.003)
            k.cyl(.0145, .012, (.24, y, .05), STEEL.of("d8d8d0"), (0, 0, 90), sides=10, bevel=.001, fine=1)
        k.pane(.10, .06, (-.55, -.30, .003), None, mat=PAPER, fine=1)
    else:
        k.cyl(.060, 1.52, (0, .10, .10), RUST, (0, 0, 90), sides=18)
        for x in (-.70, .02, .70):
            k.cyl(.082, .030, (x, .10, .10), RUST.shade(.8), (0, 0, 90), sides=18, bevel=.003)
            for i in range(6):
                a = TAU * i / 6
                k.cyl(.008, .044, (x, .10 + math.cos(a) * .070, .10 + math.sin(a) * .070), CAST, (0, 0, 90), sides=6, bevel=0, fine=1)
        for x in (-.40, .42):
            clamp(k, x, .10, .060, .10)
        k.soft((.17, .15, .15), (.24, .10, .10), FABRIC.of("b8b0a0"), puff=.05, round_=.4, n=8)        # somebody's idea of a repair
        for s in (-1, 1):
            k.tube([(.24 + s * .055, .10 + math.cos(a) * .078, .10 + math.sin(a) * .078) for a in [TAU * i / 14 for i in range(14)]], .004, STEEL, 5, close=True, fine=1)
        k.box((.05, .42, .002), (.25, -.18, .001), Mat("paint", "4a3a2a"), bevel=0, fine=1)
        k.box((.022, .55, .002), (.21, -.20, .0015), Mat("paint", "3a2e22"), bevel=0, fine=1)


@f_("conduit", 5)
def conduit(k, n):
    """Switches, breakers and meters with their pipes up the wall."""
    up = .84
    if n == 0:
        k.box((.13, .20, .07), (0, 0, .035), GREY, bevel=.008)
        k.box((.05, .09, .02), (0, .01, .078), BLACK, bevel=.004)
        k.box((.022, .055, .04), (0, .03, .098), RED, (24, 0, 0), bevel=.004)
        rod(k, (0, .10, .03), (0, up, .03), .011, ZINC, 10)
        k.tube([(0, up - .01, .03), (0, up + .03, .02), (0, up + .04, 0)], .011, ZINC, 8)
    elif n == 1:
        k.box((.38, .54, .10), (0, 0, .05), GREY, bevel=.006)
        k.box((.33, .48, .012), (.0, 0, .105), GREY.shade(1.1), bevel=.003)
        k.box((.018, .07, .02), (.135, 0, .118), CHROME, bevel=.003, fine=1)
        k.box((.09, .07, .001), (0, .15, .1118), Mat("paint", "e0b020"), bevel=0, fine=1)
        k.cut([(-.030, .125), (.030, .125), (0, .177)], .001, (0, 0, .1128), BLACK, fine=1)
        for x in (-.10, .0, .11):
            rod(k, (x, .27, .04), (x, up, .04), .014, ZINC, 10)
            k.cyl(.020, .022, (x, .281, .04), ZINC, sides=8, bevel=.002, fine=1)
            k.tube([(x, up - .01, .04), (x, up + .03, .03), (x, up + .045, 0)], .014, ZINC, 8)
        rod(k, (-.10, -.27, .04), (-.10, -.72, .04), .011, ZINC, 10)
        k.box((.10, .13, .055), (-.10, -.78, .028), ZINC, bevel=.006)
        for y in (-.75, -.81):
            k.box((.045, .034, .004), (-.10, y, .056), BLACK, bevel=.004, fine=1)
    elif n == 2:
        for i, x in enumerate((-.22, .0, .22)):          # three meters on a board
            if i == 0:
                k.box((.72, .50, .022), (0, 0, .011), WOOD.of("6a4a30"), bevel=.004)
            k.box((.16, .22, .05), (x, -.06, .046), BLACK, bevel=.012)
            k.lathe([(0, .085), (.055, .080), (.072, .055), (.074, 0)], (x, .08, .022), GLASS, (90, 0, 0), sides=22)
            k.cyl(.058, .004, (x, .08, .034), WHITE, (90, 0, 0), sides=22, bevel=0)
            k.box((.070, .016, .003), (x, .105, .038), BLACK, bevel=0, fine=1)
            k.cyl(.036, .003, (x, .065, .062), STEEL, sides=20, bevel=0, fine=1)
            k.tube([(x, .165, .04), (x, .30, .04), (x * .5, .44, .04), (x * .5, up, .04)], .009, BLACK, 7)
        for x in (-.11, 0, .11):
            k.tube([(x, up - .01, .04), (x, up + .03, .02), (x, up + .035, 0)], .009, BLACK, 6)
    elif n == 3:
        k.push((-.34, 0, 0))
        k.box((.09, .13, .05), (0, 0, .025), ZINC, bevel=.006)
        k.box((.030, .05, .008), (0, 0, .054), WHITE, bevel=.002)
        k.box((.012, .024, .016), (0, .006, .060), WHITE, (22, 0, 0), bevel=.002)
        k.tube([(0, .065, .025), (0, .44, .025), (.03, .47, .025), (.62, .47, .025)], .010, ZINC, 9)
        for x, y in ((0, .28), (.30, .47)):
            k.box((.045, .045, .03), (x, y, .016), ZINC, bevel=.002, fine=1)
        k.box((.11, .11, .06), (.68, .47, .03), ZINC, bevel=.006)
        k.ball(.052, (.68, .43, .055), glow("fff0d0", 1.4), 16, squash=(1, 1.2, 1))
        for i in range(5):
            a = TAU * i / 5
            k.tube([(.68 + math.cos(a) * .056, .47, .055 + math.sin(a) * .050), (.68 + math.cos(a) * .062, .42, .055 + math.sin(a) * .056), (.68, .355, .055)], .0028, CAST, 5, fine=1)
        k.pop()
    else:
        k.box((.26, .34, .12), (0, 0, .06), Mat("paint", "c8ccc8"), bevel=.018)       # an alarm bell and its box
        for i in range(6):
            k.box((.15, .006, .002), (0, -.10 + i * .018, .1205), BLACK, bevel=0, fine=1)
        k.cyl(.009, .006, (.085, .12, .122), glow("40e060", 1.5), (90, 0, 0), sides=10, bevel=0)
        k.lathe([(0, .075), (.055, .068), (.095, .035), (.102, .004), (.096, .0), (0, 0)], (0, .38, .035), RED, (90, 0, 0), sides=26)
        k.cyl(.014, .02, (0, .38, .116), BRASS, (90, 0, 0), sides=10)
        rod(k, (0, .17, .03), (0, .29, .03), .008, ZINC, 8)
        rod(k, (0, .47, .03), (0, up, .03), .008, ZINC, 8)
        k.tube([(0, up - .01, .03), (0, up + .03, .02), (0, up + .035, 0)], .008, ZINC, 6)


@f_("paint_shelf", 4)
def paint_shelf(k, n):
    """Two boards on brackets: paint, jars of screws, what nobody throws away."""
    w = 1.06
    for y in (-.30, .10):
        k.box((w, .024, .24), (0, y, .13), RAW if n != 2 else GREY, bevel=.002)
        for x in (-.40, .40):
            k.tube([(x, y - .16, .006), (x, y - .016, .006), (x, y - .016, .20)], .006, CAST, 5)
            rod(k, (x, y - .15, .010), (x, y - .02, .17), .004, CAST, 5)
    for row, y in enumerate((-.288, .112)):
        x = -w / 2 + .10
        i = 0
        while x < w / 2 - .08:
            pick = (i * 3 + row * 2 + n * 5 + k.r.randrange(2)) % 6
            z = .13 + k.r.uniform(-.02, .02)
            if pick in (0, 3) or (n == 0 and pick != 5):
                r = k.r.choice((.062, .075, .050))
                tin(k, x, y, z, r, r * 2.1, TINS[k.r.randrange(len(TINS))], 0, k.r.random() < .25)
                if r < .06 and k.r.random() < .7:
                    tin(k, x, y + r * 2.1 + .003, z, r, r * 2.1, TINS[k.r.randrange(len(TINS))], 0)
                x += r * 2 + .025
            elif pick == 1:                              # a jar of screws
                k.lathe([(0, 0), (.036, 0), (.038, .01), (.038, .075), (.030, .088), (.030, .095)], (x, y, z), GLASS, sides=16)
                k.cyl(.032, .05, (x, y + .029, z), RUST if n % 2 else STEEL, sides=14, bevel=.004)
                k.cyl(.033, .014, (x, y + .10, z), BRASS if n % 2 else RED, sides=16, bevel=.002)
                x += .095
            elif pick == 2:
                k.box((.17, .11, .15), (x + .03, y + .055, z), CARD, (0, k.r.uniform(-8, 8), 0), bevel=.003)
                k.box((.172, .012, .05), (x + .03, y + .105, z), Mat("paint", "c8b088"), bevel=0, fine=1)
                x += .22
            elif pick == 4:                              # an oil can with its spout
                k.cyl(.045, .10, (x, y + .05, z), RED, sides=18, bevel=.004)
                k.lathe([(.045, 0), (.030, .035), (.010, .05), (0, .05)], (x, y + .10, z), RED, sides=18)
                rod(k, (x, y + .15, z), (x + .05, y + .25, z + .02), .0045, BRASS, 7)
                x += .13
            else:                                        # brushes in a tin
                k.cyl(.040, .11, (x, y + .055, z), ZINC, sides=16, bevel=.002)
                for j in range(3):
                    a = j * 2.1 + n
                    p = (x + math.cos(a) * .014, y + .09, z + math.sin(a) * .014)
                    q = (x + math.cos(a) * .045, y + .24, z + math.sin(a) * .035)
                    rod(k, p, q, .0065, WOOD.of(("c89a5a", "a83a2a", "3a5a7a")[j]), 6)
                    k.box((.034, .05, .012), (q[0], q[1] + .02, q[2]), FABRIC.of("3a2e22"), (0, j * 40, 0), bevel=.004, fine=1)
                x += .11
            i += 1
    if n in (1, 3):                                      # a rag over the edge
        k.soft((.14, .20, .02), (-.18, -.36, .262), FABRIC.of("b85a3a" if n == 1 else "8a9aa0"), puff=.05, round_=.3, rough=.01, n=7)


@f_("ladder_wall", 2)
def ladder_wall(k, n):
    """Hung up flat on two hooks."""
    m, r = (RAW, WOOD.of("a07a4a")) if n == 0 else (ZINC, STEEL)
    for y in (-.17, .17):
        k.box((1.96, .062, .026), (0, y, .085), m, bevel=.003)
    for i in range(7):
        rod(k, (-.84 + i * .28, -.16, .085), (-.84 + i * .28, .16, .085), .013, r, 9)
    for x in (-.66, .66):
        k.tube([(x, .27, .004), (x, .20, .004), (x, .20, .12), (x, .235, .135)], .008, CAST, 7)
        k.box((.03, .12, .008), (x, .25, .004), CAST, bevel=.001, fine=1)
    if n == 0:                                           # and a coil of rope over it
        for j in range(5):
            k.tube([(.28 + math.cos(a) * (.10 + j * .006), -.02 + math.sin(a) * (.20 + j * .006) - .02, .112 + j * .010) for a in [TAU * i / 26 for i in range(26)]], .008, FABRIC.of("c0a878"), 6, close=True, fine=0 if j < 3 else 1)


@f_("hose_reel", 2)
def hose_reel(k, n):
    if n == 0:                                           # a fire hose behind glass
        k.box((.68, .74, .17), (0, 0, .085), RED, bevel=.008)
        k.box((.60, .66, .004), (0, 0, .1705), Mat("paint", "3a1410"), bevel=0)
        for j in range(9):
            r = .06 + j * .024
            k.tube([(math.cos(a) * r, math.sin(a) * r + .02, .174) for a in [TAU * i / 28 for i in range(28)]], .010, FABRIC.of("d8d0b8"), 6, close=True, fine=0 if j % 2 == 0 else 1)
        rod(k, (.15, -.27, .18), (.27, -.10, .18), .014, BRASS, 10)
        k.box((.62, .68, .004), (0, 0, .196), GLASS, bevel=0)
        for s in (-1, 1):
            k.box((.040, .74, .030), (s * .32, 0, .185), RED, bevel=.003)
            k.box((.68, .040, .030), (0, s * .35, .185), RED, bevel=.003)
        k.box((.02, .06, .02), (.32, 0, .208), CHROME, bevel=.003, fine=1)
    else:                                                # a garden hose over half a rim
        k.lathe([(.11, 0), (.13, .02), (.13, .15), (.17, .17)], (0, .10, 0), ZINC, (90, 0, 0), sides=22)
        g = RUBBER.of("2a5a34")
        for j in range(7):
            q = .036 + (j % 4) * .032
            f = 1.0 + (j // 4) * .16
            k.tube([(math.cos(a) * .145 * f, .02 + math.sin(a) * (.245 if math.sin(a) < 0 else .225) * f, q) for a in [TAU * i / 26 for i in range(26)]], .0125, g, 7, close=True, fine=0 if j < 5 else 1)
        k.tube([(.15, -.05, .05), (.18, -.24, .07), (.15, -.38, .06)], .0125, g, 7)
        rod(k, (.15, -.37, .06), (.142, -.46, .058), .012, BRASS, 9)


@f_("broom_rack", 3)
def broom_rack(k, n):
    """A rail with a broom, a shovel, a mop, a rake hanging from it."""
    k.box((.86, .07, .022), (0, .58, .011), RAW, bevel=.003)
    what = [("broom", "shovel", "dustpan", "mop"), ("rake", "spade", "broom", "saw"), ("mop", "squeegee", "broom", "dustpan")][n]
    for i, w in enumerate(what):
        x = -.33 + i * .22
        k.tube([(x, .58, .02), (x, .58, .07), (x, .60, .085)], .005, CAST, 6)
        handle = WOOD.of(("c8a068", "a8402e", "3a5a7a", "b8925a")[(i + n) % 4])
        if w in ("dustpan", "saw"):
            k.tube([(x, .56, .06), (x, .60, .06)], .004, CAST, 5, fine=1)
        else:
            rod(k, (x, .60, .06), (x, -.46, .05), .0125, handle, 9)
        if w == "broom":
            k.box((.26, .045, .055), (x, -.47, .055), handle, bevel=.008)
            k.box((.25, .10, .045), (x, -.54, .055), FABRIC.of("b89a58"), bevel=.004, taper=(1.08, 1.3))
        elif w == "mop":
            k.box((.12, .035, .04), (x, -.44, .052), BLACK, bevel=.006)
            for j in range(9):
                q = -.055 + j * .0138
                k.tube([(x + q * .7, -.45, .055), (x + q * 1.5, -.58, .055 + .02 * math.sin(j)), (x + q * 1.3, -.70 + .02 * math.cos(j * 2), .05)], .010, FABRIC.of("cfc8b8"), 5, fine=0 if j % 2 == 0 else 1)
        elif w in ("shovel", "spade"):
            k.cut([(-.10, .02), (.10, .02), (.105, -.16), (.05 if w == "shovel" else .10, -.27), (0, -.30 if w == "shovel" else -.27), (-.05 if w == "shovel" else -.10, -.27), (-.105, -.16)], .004, (x, -.44, .055), STEEL if w == "spade" else RUST, bevel=.001)
            k.box((.12, .024, .024), (x, .62, .06), handle, bevel=.006)
        elif w == "rake":
            k.box((.32, .022, .02), (x + .02, -.47, .05), CAST, bevel=.003)
            for j in range(9):
                rod(k, (x - .13 + j * .0375, -.47, .05), (x - .13 + j * .0375, -.55, .065), .0035, CAST, 5, )
        elif w == "squeegee":
            k.box((.34, .03, .02), (x - .02, -.47, .05), ZINC, bevel=.003)
            k.box((.34, .03, .006), (x - .02, -.495, .05), RUBBER, bevel=.001)
        elif w == "dustpan":
            k.box((.030, .16, .018), (x, .50, .055), RED, bevel=.006)
            k.box((.23, .22, .010), (x, .32, .035), RED, (-8, 0, 0), bevel=.003)
            for s in (-1, 1):
                k.box((.008, .22, .045), (x + s * .112, .32, .055), RED, (-8, 0, 0), bevel=.002)
        else:
            k.cut([(-.05, .0), (.05, .0), (.045, -.50), (.0, -.50)], .002, (x, .44, .05), STEEL, bevel=0)
            k.cut([(-.055, .0), (.06, .0), (.07, .13), (-.02, .13)], .022, (x, .43, .04), WOOD, bevel=.004)


@f_("vent_grille", 3)
def vent_grille(k, n):
    """Where the air comes from: slats, a round one, a fan in a frame that hasn't turned for years."""
    if n == 0:
        k.box((.56, .36, .016), (0, 0, .008), GREY, bevel=.004)
        k.box((.50, .30, .002), (0, 0, .017), BLACK, bevel=0)
        for i in range(9):
            k.box((.50, .026, .003), (0, -.132 + i * .033, .026), GREY.shade(1.1), (38, 0, 0), bevel=0)
        for x in (-.26, .26):
            for y in (-.16, .16):
                k.cyl(.006, .004, (x, y, .018), STEEL, (90, 0, 0), sides=8, bevel=0, fine=2)
        k.tube([(.12, -.14, .03), (.14, -.24, .06), (.12, -.30, .05)], .002, FABRIC.of("a02a2a"), 4, fine=1)      # a ribbon, to see whether it blows
    elif n == 1:
        k.lathe([(.20, 0), (.20, .012), (.165, .03), (.16, .004)], (0, 0, 0), ZINC, (90, 0, 0), sides=28)
        k.cyl(.165, .002, (0, 0, .004), BLACK, (90, 0, 0), sides=24, bevel=0)
        for i in range(7):
            y = -.126 + i * .042
            w = 2 * math.sqrt(.163 ** 2 - y * y)
            k.box((w, .030, .003), (0, y, .018), ZINC, (40, 0, 0), bevel=0)
    else:
        for s in (-1, 1):
            k.box((.045, .52, .09), (s * .2375, 0, .045), RUST, bevel=.003)
            k.box((.52, .045, .09), (0, s * .2375, .045), RUST, bevel=.003)
        k.box((.44, .44, .004), (0, 0, .004), BLACK, bevel=0)
        for i in range(5):
            a = TAU * i / 5 + .3
            k.push((math.cos(a) * .115, math.sin(a) * .115, .05), (0, 0, math.degrees(a)))
            k.box((.17, .10, .003), (0, 0, 0), CAST, (28, 0, 0), bevel=.001)
            k.pop()
        k.cyl(.040, .05, (0, 0, .05), CAST, (90, 0, 0), sides=14, bevel=.005)
        for i in range(5):
            k.tube([(math.cos(a) * (.045 + i * .042), math.sin(a) * (.045 + i * .042), .088) for a in [TAU * j / 24 for j in range(24)]], .002, STEEL, 4, close=True, fine=0 if i % 2 else 1)
        for i in range(2):
            rod(k, (-.215 * (1 - i), -.215 * i, .088), (.215 * (1 - i), .215 * i, .088), .003, STEEL, 5)


@f_("clipboards", 3)
def clipboards(k, n):
    """Lists that somebody has to sign, side by side on nails."""
    many = (3, 4, 2)[n]
    for i in range(many):
        x = (i - (many - 1) / 2) * .27
        t = k.r.uniform(-4, 4)
        k.push((x, k.r.uniform(-.01, .01), 0), (0, 0, t))
        k.box((.225, .32, .005), (0, 0, .008), WOOD.of("7a5636") if n != 1 else PLASTIC.of(("2a4a6a", "a83a2a", "d8b040", "3a5a3a")[i]), bevel=.002)
        for j in range(3):
            k.box((.200, .272, .0012), (k.r.uniform(-.003, .003), -.012 - j * .002, .0115 + j * .0014), PAPER if j else PAPER.of("e8e0c0"), (0, 0, k.r.uniform(-1.2, 1.2)), bevel=0, fine=0 if j == 2 else 2)
        for j in range(10):
            k.box((k.r.uniform(.07, .15), .0035, .0004), (-.02, .085 - j * .021, .0152), Mat("paint", "3a3c44"), bevel=0, fine=1)
            k.box((.010, .010, .0004), (-.086, .085 - j * .021, .0152), Mat("paint", "2a4a8a"), bevel=0, fine=2)
        k.box((.10, .026, .012), (0, .142, .017), CHROME, bevel=.003)
        k.tube([(-.025, .150, .016), (0, .172, .016), (.025, .150, .016)], .003, CHROME, 5, fine=1)
        if i == 1:                                       # the pen on its string
            k.tube([(.05, .14, .016), (.12, .02, .02), (.10, -.10, .02)], .0012, FABRIC.of("d8d0b8"), 4, fine=1)
            rod(k, (.10, -.10, .02), (.105, -.23, .018), .004, Mat("plastic", "2a4aa0"), 7)
        k.pop()


# ------------------------------------------------------------------------------------------------- on the floor, before a wall
@f_("radiator_old", 3)
def radiator_old(k, n):
    """Cast iron, painted over more than once."""
    m = (Mat("paint", "d8d2c0"), Mat("paint", "8a8f86"), CAST)[n]
    w = (12, 9, 14)[n]
    h = (.68, .80, .58)[n]
    for i in range(w):
        x = (i - (w - 1) / 2) * .062
        for z in (-.05, .05):
            k.tube([(x, .10, z), (x, h - .05, z)], .020, m, 9, flat=1.0)
        for y in (.10, h - .05):
            k.ball(.034, (x, y, 0), m, 10, squash=(.86, 1.0, 2.1))
        if n != 1 and i % 2 == 0:
            k.box((.030, h * .5, .010), (x, h * .5, .052), m.shade(.94), bevel=.004, fine=1)
    for s in (-1, 1):
        x = s * (w - 1) / 2 * .062
        for z in (-.05, .05):
            k.tube([(x, .11, z), (x + s * .008, .05, z * 1.2), (x + s * .012, 0, z * 1.35)], [.022, .015, .021], m, 8)
    x = (w - 1) / 2 * .062
    k.tube([(x + .02, .10, 0), (x + .11, .10, 0), (x + .11, 0, 0)], .013, COPPER, 9)
    k.cyl(.020, .05, (x + .11, .13, 0), BRASS, sides=12, bevel=.003)
    k.cyl(.028, .022, (x + .11, .165, 0), BLACK, sides=14, bevel=.005)
    if n == 0:                                           # socks to dry
        for i, c in enumerate(("7a3a3a", "7a3a3a", "4a5a6a")):
            k.soft((.075, .20, .11), (-.22 + i * .12, h - .09, .02), Mat("knit", c), puff=.12, round_=.35, rough=.008, n=7)
    elif n == 2:
        k.box((.92, .024, .20), (0, h + .012, 0), WOOD.of("7a5636"), bevel=.004)
        k.lathe([(0, 0), (.045, 0), (.062, .10), (.066, .105), (.054, .10), (0, .09)], (-.26, h + .024, 0), CERAMIC.of("b8603a"), sides=18)
        for i in range(7):                               # a cactus nobody waters
            a = i * 2.4
            k.tube([(-.26, h + .12, 0), (-.26 + math.cos(a) * .03, h + .19, math.sin(a) * .03), (-.26 + math.cos(a) * .055, h + .22 + .01 * i, math.sin(a) * .055)], [.012, .010, .003], Mat("leaf", "5a7a4a"), 6)


@f_("frames_stack", 4)
def frames_stack(k, n):
    """Pictures nobody hangs up any more, leaning on the wall one before the other."""
    many = (4, 3, 5, 2)[n]
    for i in range(many):
        w, h = k.r.uniform(.42, .78), k.r.uniform(.40, .82)
        if i == many - 1:
            w, h = w * .8, h * .78
        z = -.16 + i * .055
        lean = 9 + i * 1.6
        k.push((k.r.uniform(-.09, .09), 0, z + h * math.sin(math.radians(lean)) * .5 + .04), (-lean, k.r.uniform(-3, 3), 0))
        f = (Mat("paint", "8a6c34"), WOOD.of("4a2e1c"), WOOD.of("b08a5a"), BLACK, WHITE)[(i * 2 + n) % 5]
        b = k.r.uniform(.030, .055)
        for s in (-1, 1):
            k.box((b, h, .026), (s * (w - b) / 2, h / 2, 0), f, bevel=.005)
            k.box((w - b * 2, b, .026), (0, h / 2 + s * (h - b) / 2, 0), f, bevel=.005)
        back = i == many - 1 and n % 2 == 1              # that one stands with its back to us
        c = ("8a9aa0", "c8a878", "5a6a4a", "a86a4a", "3a4a6a")[(i + n) % 5]
        k.box((w - b * 1.6, h - b * 1.6, .008), (0, h / 2, 0), CARD.shade(.8) if back else Mat("paint", c), bevel=0)
        if back:
            for s in (-1, 1):
                k.box((w - b * 1.4, .022, .010), (0, h / 2 + s * h * .22, .006), RAW, bevel=.001)
        else:                                            # some landscape: ground, hills, a sun
            u, v = (w - b * 1.8) / 2, (h - b * 1.8) / 2
            k.cut([(-u, -v), (u, -v), (u, -v * .25), (u * .4, -v * .05), (-u * .2, -v * .3), (-u, -v * .1)], .002, (0, h / 2, .005), Mat("paint", ("3a4a34", "6a4a30", "2a3a4a")[i % 3]))
            k.cut([(-u, -v * .1), (-u * .5, v * .35), (-u * .1, v * .02), (u * .35, v * .45), (u, -v * .05), (u, -v * .3), (-u, -v * .3)], .001, (0, h / 2, .0045), Mat("paint", ("7a8a8a", "a8805a", "5a6a7a")[(i + n) % 3]), fine=1)
            k.cyl(min(u, v) * .16, .001, (u * .5, h / 2 + v * .66, .0048), Mat("paint", "e8c878"), (90, 0, 0), sides=14, bevel=0, fine=1)
        k.pop()


@f_("stepladder", 3)
def stepladder(k, n):
    """Folded, against the wall."""
    m, t = ((RAW, WOOD.of("b08a5a")), (ZINC, STEEL), (Mat("paint", "d8a628"), BLACK))[n]
    h = (1.55, 1.75, 1.20)[n]
    k.push((0, 0, .10), (-6, 0, 0))
    for s in (-1, 1):
        k.box((.030, h, .065), (s * .21, h / 2, .02), m, (0, 0, s * 2.0), bevel=.004)
        k.box((.024, h * .95, .040), (s * .185, h * .475, -.05), m.shade(.9), (0, 0, s * 1.5), bevel=.003)
        k.box((.038, .025, .072), (s * .235, .012, .02), RUBBER, bevel=.004, fine=1)
    steps = int(h / .27)
    for i in range(1, steps + 1):
        w = .42 - i * .020
        k.box((w, .022, .085), (0, i * .27 - .03, .025), t, (6, 0, 0), bevel=.003)
        k.box((w - .05, .016, .022), (0, i * .27 - .12, -.05), m.shade(.85), bevel=.002, fine=1)
    k.box((.44, .030, .17), (0, h + .010, -.005), t, bevel=.006)
    if n == 0:
        for q in ((-.10, .05), (.06, .03), (.13, .06)):  # splashes
            k.box((.035, .004, .022), (q[0], .27 * 3 - .018, q[1]), WHITE, (6, 30, 0), bevel=.001, fine=1)
        k.soft((.16, .24, .03), (.10, h - .09, .10), FABRIC.of("b8b0a0"), puff=.08, round_=.3, rough=.01, n=7)
    k.pop()


@f_("rolled_rugs", 3)
def rolled_rugs(k, n):
    """Carpets rolled up: standing in the corner, or one on the other."""
    cols = ("7a2e2a", "3a4a5a", "8a7248", "4a5a3e", "6a3a4a")
    def roll(p, q, r, c):
        k.tube([p, q], r, CARPET.of(c), 16)
        a = [q[i] - p[i] for i in range(3)]
        long = math.sqrt(sum(x * x for x in a))
        turn = (math.degrees(math.acos(a[1] / long)), math.degrees(math.atan2(a[0], a[2])), 0)
        for e, s in ((q, 1), (p, -1)):
            k.push(e, turn)
            k.tube([(math.cos(b) * r * (.90 - b * .042), s * .002, math.sin(b) * r * (.90 - b * .042)) for b in [i * .5 for i in range(38)]], .004, CARPET.of(c).shade(.55), 4, fine=1)
            k.pop()
        for t in (.25, .75):
            mid = tuple(p[i] + a[i] * t for i in range(3))
            k.push(mid, turn)
            k.tube([(math.cos(b) * (r + .003), 0, math.sin(b) * (r + .003)) for b in [TAU * i / 16 for i in range(16)]], .004, FABRIC.of("d8c8a0"), 5, close=True, fine=1)
            k.pop()
    if n == 0:
        for i, (x, h, r) in enumerate(((-.22, 1.62, .085), (-.02, 1.35, .070), (.17, 1.80, .095))):
            roll((x, 0, .06 + i * .01), (x + (.03, -.02, .02)[i], h, -.06), r, cols[i])
    elif n == 1:
        for i, (y, z, r) in enumerate(((.10, -.10, .10), (.09, .10, .09), (.255, .0, .085))):
            roll((-.55 + i * .03, y, z), (.55 - i * .02, y, z + .01), r, cols[i + 1])
    else:
        roll((-.10, 0, .08), (-.06, 1.30, -.08), .11, cols[4])
        roll((.15, 0, .06), (.12, 1.95, -.10), .055, "b8a888")


@f_("paint_cans", 4)
def paint_cans(k, n):
    """Left over after the last time somebody painted here."""
    spots = [((-.13, .0, .085), (.06, .02, .075), (-.02, -.14, .06)), ((0, 0, .15),), ((-.10, -.03, .075), (.09, -.05, .075), (0, .11, .05), (-.01, -.04, .0)), ((-.08, 0, .085), (.12, .03, .06))][n]
    for i, (x, z, r) in enumerate(spots):
        if r == 0:
            tin(k, x, .162, z, .072, .15, TINS[4], 0)
        elif r > .12:                                    # a big bucket with a roller on it
            k.lathe([(0, 0), (.120, 0), (.148, .33), (.155, .335), (.155, .35), (.143, .35), (.140, .30), (0, .30)], (x, 0, z), PLASTIC.of("e0ddd2"), sides=24)
            k.cyl(.139, .002, (x, .302, z), Mat("paint", TINS[1]), sides=22, bevel=0)
            k.box((.12, .10, .002), (x, .17, z + .137), Mat("paint", TINS[1]), (-5, 0, 0), bevel=0, fine=1)
            k.cyl(.026, .21, (x, .378, z + .02), FABRIC.of(TINS[1]), (0, 20, 90), sides=14, bevel=.006)
            k.tube([(x + .10, .378, z - .02), (x + .14, .40, z - .04), (x + .10, .40, z - .12), (x + .02, .39, z - .14)], .004, STEEL, 6)
            rod(k, (x + .02, .39, z - .14), (x - .06, .375, z - .24), .013, PLASTIC.of("d87a2a"), 9)
        else:
            tin(k, x, 0, z, r, r * 2.05, TINS[(i + n * 2) % 7], 0, i == 0)
    if n in (0, 3):
        rod(k, (-.13 if n == 0 else -.08, .178, .06), (.0, .186, -.03), .007, WOOD.of("c89a5a"), 7)
        k.box((.055, .008, .040), (-.15 if n == 0 else -.10, .178, .075), FABRIC.of("3a2e22"), (0, 38, 0), bevel=.002, fine=1)
    if n == 2:
        k.box((.40, .003, .34), (0, .0015, .02), PAPER.of("d8d2c0"), (0, 12, 0), bevel=0)
    for i in range(5):
        a = i * 1.9 + n
        k.cyl(k.r.uniform(.008, .022), .001, (math.cos(a) * .22, .004, math.sin(a) * .17), Mat("paint", TINS[(n * 2) % 7]), sides=10, bevel=0, fine=1)


@f_("planks_lean", 3)
def planks_lean(k, n):
    """What was left over from building, stood against the wall: boards, pipes, a door."""
    if n == 0:
        for i in range(6):
            h, w = k.r.uniform(1.4, 2.05), k.r.choice((.09, .14, .19))
            k.box((w, h, .024), (-.24 + i * .095, h / 2 * .985, .02 + i % 3 * .028), RAW.shade(k.r.uniform(.75, 1.1)), (-6, 0, k.r.uniform(-3.5, 3.5)), bevel=.002)
    elif n == 1:
        for i in range(7):
            h, r = k.r.uniform(1.3, 2.05), k.r.choice((.012, .018, .026))
            x = -.20 + i * .066
            m = (COPPER, ZINC, PLASTIC.of("d8d8d0"), RUST)[i % 4]
            k.tube([(x + k.r.uniform(-.04, .04), 0, .10), (x, h, -.09)], r, m, 10)
    else:
        k.push((0, 0, .06), (-6, 0, 0))
        c = Mat("paint", "7a9088")
        k.box((.74, 1.96, .035), (0, .98, 0), c, bevel=.003)
        for x in (-.17, .17):
            for y, h in ((.44, .62), (1.20, .66), (1.72, .24)):
                k.box((.25, h, .004), (x, y, .0185), c.shade(.72), bevel=0)
                k.box((.205, h - .045, .010), (x, y, .020), c.shade(.96), bevel=.006)
        k.ball(.028, (.31, .95, .055), BRASS, 14)
        k.box((.045, .18, .004), (.31, .92, .020), BRASS, bevel=.002)
        k.pop()
        k.box((.09, 1.55, .022), (.36, .775, .16), RAW, (-7, 0, 5), bevel=.002)


@f_("fan_floor", 2)
def fan_floor(k, n):
    """A fan on its foot, a heater with a cord."""
    if n == 0:
        k.cyl(.17, .025, (0, .0125, 0), BLACK, sides=26, bevel=.008)
        rod(k, (0, .02, 0), (0, .84, 0), .013, CHROME, 10)
        k.push((0, .92, 0), (-8, 16, 0))
        k.cyl(.055, .14, (0, 0, -.07), BLACK, (90, 0, 0), sides=18, bevel=.012)
        for z in (.0, .085):
            for i in range(6):
                k.tube([(math.cos(a) * (.035 + i * .031), math.sin(a) * (.035 + i * .031), z + (.02 if z else -.0) * (1 - i / 6)) for a in [TAU * j / 28 for j in range(28)]], .0022, CHROME, 4, close=True, fine=0 if i in (1, 3, 5) else 1)
            for i in range(12):
                a = TAU * i / 12
                rod(k, (math.cos(a) * .03, math.sin(a) * .03, z + (.02 if z else 0)), (math.cos(a) * .19, math.sin(a) * .19, z), .0018, CHROME, 4)
        for i in range(3):
            a = TAU * i / 3
            k.push((math.cos(a) * .095, math.sin(a) * .095, .045), (0, 0, math.degrees(a)))
            k.box((.14, .10, .004), (0, 0, 0), PLASTIC.of("7ab0c0"), (22, 0, 0), bevel=.001)
            k.pop()
        k.pop()
    else:
        c = Mat("paint", "d8d4c8")
        for i in range(8):
            k.box((.030, .50, .15), (-.21 + i * .06, .34, 0), c, bevel=.014)
        k.box((.05, .46, .16), (.27, .34, 0), c.shade(.9), bevel=.008)
        for y in (.26, .42):
            k.cyl(.020, .012, (.27, y, .086), BLACK, (90, 0, 0), sides=14, bevel=.003)
        k.box((.008, .014, .003), (.27, .50, .082), glow("ff5a30", 2.0), bevel=0, fine=1)
        for x in (-.18, .20):
            k.box((.03, .03, .26), (x, .055, 0), CAST, bevel=.004)
            for z in (-.12, .12):
                k.cyl(.022, .018, (x, .022, z), BLACK, (0, 0, 90), sides=12, bevel=.004)
        k.tube([(.27, .14, -.08), (.32, .02, -.10), (.38, .006, .02), (.30, .006, .16), (.12, .006, .20)], .005, BLACK, 5)


@f_("broken_chairs", 3)
def broken_chairs(k, n):
    """Two chairs, one upside down on the other; a stool without a leg; a pile of folding chairs."""
    if n == 2:
        for i in range(5):
            m = Mat("paint", ("5a6a5a", "6a5a4a")[i % 2])
            k.push((0, 0, -.10 + i * .042), (-7, 0, k.r.uniform(-2, 2)))
            for s in (-1, 1):
                k.tube([(s * .21, 0, 0), (s * .205, .50, 0), (s * .19, .93, 0)], .010, m, 7)
                k.tube([(s * .185, 0, -.012), (s * .18, .62, -.012)], .009, m, 6, fine=1)
            k.box((.36, .16, .010), (0, .82, .004), m, bevel=.004)
            k.box((.36, .36, .012), (0, .40, .004), m.shade(1.1), bevel=.004)
            k.pop()
        return
    w = WOOD.of(("7a4a2a", "3a4a4a")[n])
    def chair(legs):
        k.box((.42, .028, .40), (0, .45, 0), w, bevel=.006)
        for i, (x, z) in enumerate(((-.18, -.17), (.18, -.17), (-.18, .17), (.18, .17))):
            if i < legs:
                rod(k, (x, .45, z), (x * 1.08, 0, z * 1.08), .016, w, 9)
        for x in (-.18, .18):
            rod(k, (x, .45, -.18), (x * .96, .92, -.23), .015, w, 9)
        for y in (.62, .74, .87):
            k.box((.35, .045, .014), (0, y, -.20 - (y - .45) * .10), w, bevel=.004)
        for s in (-1, 1):
            rod(k, (s * .19, .20, -.17), (s * .19, .20, .17), .009, w, 7, )
    chair(4)
    if n == 0:
        k.push((.02, .94, -.01), (180, 24, 0))
        chair(3)
        k.pop()
    else:
        k.soft((.40, .09, .36), (0, .50, .01), CARD.of("a88a5a"), puff=.05, round_=.2, n=7)      # and a box of papers on it
        k.box((.34, .20, .27), (0, .565, .0), CARD, (0, 9, 0), bevel=.003)
        for i in range(7):
            k.box((.25, .19 + (i % 3) * .015, .004), (0, .585, -.09 + i * .028), PAPER.of(("e8e0c8", "c8b890", "a8b8c0")[i % 3]), (k.r.uniform(-5, 5), 9, 0), bevel=0, fine=1)
