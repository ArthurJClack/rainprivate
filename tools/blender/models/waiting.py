"""Where one waits to be called: hospitals and clinics (data/interiors/decor.json, kits.json `lead`). Standing things: origin on the
floor in the middle, front +z. What hangs on a wall: origin at the middle of its back."""
import math

from kit import CHROME, CLOTH, GLASS, PAPER, PLASTIC, STEEL, WOOD, Mat, glow
from .house import f_
from .rough import WHITE
from .tools import TAU, rod

BLACK = PLASTIC.of("17181a")
GAY = ("d8402e", "e8b83a", "2a7ab0", "3a9a5a", "8a4a9a", "e87a2a")
# Seven strokes: top, upper right, lower right, bottom, lower left, upper left, middle.
DIGITS = ("1111110", "0110000", "1101101", "1111001", "0110011", "1011011", "1011111", "1110000", "1111111", "1111011")


def digit(k, x, y, z, h, n, mat, dark):
    w = h * .5
    t = h * .12
    for i, (px, py, across) in enumerate(((0, 1, 1), (1, .5, 0), (1, -.5, 0), (0, -1, 1), (-1, -.5, 0), (-1, .5, 0), (0, 0, 1))):
        on = DIGITS[n][i] == "1"
        k.box((w * .78, t, .002) if across else (t, h * .40, .002), (x + px * w * .5, y + py * h * (.5 if across else .5) * (1 if across else .98) * (1 if across else .5), z), mat if on else dark, bevel=0, fine=0 if on else 1)


@f_("play_table", 3)
def play_table(k, n):
    """For those who are too small to read magazines: beads on wires, blocks, a drawing half done."""
    top = Mat("paint", ("e8c040", "4a9ab0", "d86a4a")[n])
    k.cyl(.34, .035, (0, .46, 0), top, sides=30, bevel=.010)
    for i in range(3):
        a = TAU * i / 3 + .4
        rod(k, (math.cos(a) * .24, .45, math.sin(a) * .24), (math.cos(a) * .30, 0, math.sin(a) * .30), .020, WOOD.of("d0a878"), 10)
    for i in range(3):                                   # little stools
        a = TAU * i / 3 + 1.4
        x, z = math.cos(a) * .52, math.sin(a) * .52
        k.cyl(.13, .04, (x, .28, z), Mat("paint", GAY[(i + n) % 6]), sides=20, bevel=.010)
        for j in range(3):
            b = TAU * j / 3 + i
            rod(k, (x + math.cos(b) * .08, .27, z + math.sin(b) * .08), (x + math.cos(b) * .11, 0, z + math.sin(b) * .11), .012, WOOD.of("d0a878"), 8)
    y = .478
    if n == 0:
        k.box((.34, .02, .20), (0, y + .01, 0), WOOD.of("c89a5a"), bevel=.004)
        for i in range(3):
            c = GAY[i * 2]
            p = []
            for j in range(26):
                t = j / 25
                p.append((-.14 + t * .28, y + .02 + math.sin(t * math.pi) * (.16 + i * .05) + math.sin(t * (9 + i * 3)) * .022 * math.sin(t * math.pi), (i - 1) * .055 + math.sin(t * 7 + i) * .02))
            k.tube(p, .004, Mat("paint", c), 6)
            for j in (6, 8, 10, 17):
                k.ball(.014, p[j], Mat("paint", GAY[(i + j) % 6]), 10, fine=0 if j < 10 else 1)
    elif n == 1:
        for i in range(9):
            a = i * 2.4
            r = .06 + .02 * i
            k.box((.045, .045, .045), (math.cos(a) * r, y + .0225, math.sin(a) * r), Mat("paint", GAY[i % 6]), (0, i * 34, 0), bevel=.004)
        for i in range(4):
            k.box((.045, .045, .045), (.02, y + .0225 + i * .0455, .02), Mat("paint", GAY[(i + 2) % 6]), (0, i * 9, 0), bevel=.004)
        k.cut([(-.03, 0), (.03, 0), (0, .05)], .045, (.02, y + .205, .02), Mat("paint", GAY[0]), bevel=.003)
    else:
        for i in range(3):
            k.box((.21, .0012, .29), (-.10 + i * .11, y + .001 + i * .0012, .02 - i * .03), PAPER, (0, -20 + i * 24, 0), bevel=0)
        k.push((.12, y + .0042, -.04), (0, 28, 0))
        k.box((.09, .0006, .08), (0, 0, .05), Mat("paint", "d8402e"), bevel=0, fine=1)
        k.cut([(-.06, 0), (.06, 0), (0, .05)], .0006, (0, 0, .01), Mat("paint", "2a7ab0"), (-90, 0, 0), fine=1)
        k.cyl(.018, .0006, (.06, 0, -.09), Mat("paint", "e8b83a"), sides=14, bevel=0, fine=1)
        k.pop()
        for i in range(7):
            a = i * 1.7
            x, z = math.cos(a) * .22, math.sin(a) * .2
            k.push((x, y + .006, z), (90, i * 50, 0))
            k.cyl(.0055, .075, (0, 0, 0), Mat("paint", GAY[i % 6]), sides=8, bevel=.001)
            k.pop()


@f_("ticket_board", 3)
def ticket_board(k, n):
    """Which number it is the turn of, and at which window."""
    k.box((.92, .40, .06), (0, 0, .03), BLACK, bevel=.010)
    k.box((.88, .36, .002), (0, 0, .061), Mat("paint", "08090a"), bevel=0)
    red = glow(("ff3a20", "40e070", "ffb030")[n], 2.4)
    dark = Mat("paint", "181412")
    num = ((0, 8, 4), (1, 1, 7), (0, 3, 9))[n]
    for i, d in enumerate(num):
        digit(k, -.30 + i * .155, -.02, .063, .19, d, red, dark)
    digit(k, .33, -.02, .063, .19, (2, 1, 3)[n], red, dark)
    k.cut([(-.03, -.035), (.035, 0), (-.03, .035)], .002, (.185, -.02, .063), red)
    for x, w in ((-.15, .24), (.33, .12)):
        k.box((w, .014, .001), (x, .145, .0625), WHITE, bevel=0, fine=1)


@f_("gel_wall", 3)
def gel_wall(k, n):
    """Something to clean one's hands with, and what else one takes off the wall in passing."""
    if n < 2:
        k.box((.30, .46, .006), (0, 0, .003), Mat("paint", ("e8ecec", "3a7a9a")[n]), bevel=.002)
        k.box((.125, .23, .10), (0, .06, .055), PLASTIC.of("e8e8e4"), bevel=.022)
        k.box((.085, .10, .004), (0, .07, .106), PLASTIC.of("8ab8c8"), bevel=.004)
        k.box((.05, .02, .05), (0, -.065, .075), BLACK, bevel=.005)
        k.box((.15, .012, .11), (0, -.15, .06), PLASTIC.of("d0d4d4"), bevel=.006)
        k.ball(.006, (.035, .15, .106), glow("40e060", 1.5), 8, fine=1)
        for i in range(3):                               # hands under a drop
            k.tube([(-.05 + i * .05, -.195, .008), (-.03 + i * .05, -.18, .008), (-.01 + i * .05, -.195, .008)], .003, Mat("paint", "2a6a8a" if n == 0 else "e8ecec"), 4, fine=1)
    else:
        for i in range(3):                               # gloves: S, M, L
            y = .15 - i * .145
            k.box((.27, .13, .10), (0, y, .055), Mat("cardboard", ("6a9ac8", "8a6ab0", "5aa88a")[i]), bevel=.003)
            k.lathe([(.05, 0), (.044, .002), (.040, .0)], (0, y, .105), PAPER, (90, 0, 0), sides=18, squash=(1.6, 1))
            k.soft((.075, .045, .03), (.0, y, .110), PLASTIC.of(("a8c8e0", "4a4a8a", "a8c8e0")[i]), puff=.2, round_=.4, rough=.006, n=6)
            k.box((.05, .03, .001), (.10, y + .035, .1055), WHITE, bevel=0, fine=1)
        for s in (-1, 1):
            k.box((.004, .44, .10), (s * .139, 0, .052), STEEL, bevel=.001)
        k.box((.28, .004, .10), (0, -.215, .052), STEEL, bevel=.001)


@f_("health_poster", 5)
def health_poster(k, n):
    """What doctors hang up: a heart, a tooth, a hand to be washed, a runner, lungs."""
    w, h = .52, .72
    ground = ("e4ece8", "d8e4ee", "f0e6d0", "dce8d4", "efe0dc")[n]
    k.box((w + .03, h + .03, .012), (0, 0, .006), (CHROME, BLACK, WHITE)[n % 3], bevel=.002)
    k.box((w, h, .001), (0, 0, .0125), Mat("paint", ground), bevel=0)
    z = .0136
    ink = Mat("paint", "2a3440")
    k.box((w * .8, .036, .0006), (0, h * .42, z), Mat("paint", ("a83a3a", "2a6a9a", "2a7a8a", "3a7a3a", "a84a5a")[n]), bevel=0)
    for i in range(5):
        k.box((w * (.74 - .11 * (i % 3)), .008, .0006), (0, -h * .33 - i * .021, z), ink, bevel=0, fine=1)
    if n == 0:
        p = [(16 * math.sin(a) ** 3 * .0085, (13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a)) * .0085) for a in [TAU * i / 40 for i in range(40)]]
        k.cut(p, .001, (0, .05, z), Mat("paint", "b8342e"))
        for q in ([(.0, .10), (.01, .16), (.05, .20)], [(-.03, .10), (-.06, .17), (-.05, .22)], [(.03, .0), (-.02, -.03), (-.05, .02)], [(.03, .0), (.05, -.04), (.02, -.08)]):
            k.tube([(x, y + .02, z + .001) for x, y in q], .007, Mat("paint", "4a6ab0" if q[0][0] <= 0 else "d86a5a"), 5, flat=.3)
    elif n == 1:
        k.cut([(-.11, .11), (-.05, .14), (0, .115), (.05, .14), (.11, .11), (.115, .02), (.07, -.16), (.04, -.16), (.02, -.05), (-.02, -.05), (-.04, -.16), (-.07, -.16), (-.115, .02)], .001, (0, .04, z), WHITE)
        k.cut([(-.045, .06), (0, .08), (.045, .06), (.035, -.02), (-.035, -.02)], .0006, (0, .04, z + .001), Mat("paint", "d86a6a"))
    elif n == 2:
        s = Mat("paint", "c89878")
        k.cut([(-.07, -.14), (.05, -.14), (.075, .02), (-.075, .02)], .001, (0, .02, z), s)
        for i, (x, t, l) in enumerate(((-.056, 6, .13), (-.018, 2, .155), (.020, -2, .145), (.056, -7, .11))):
            k.tube([(x, .03, z), (x - math.sin(math.radians(t)) * l, .03 + l, z)], .017, s, 7, flat=.08)
        k.tube([(.065, -.05, z), (.12, .03, z)], .018, s, 7, flat=.08)
        for i in range(8):
            a = i * 2.4
            k.cyl(.010 + .006 * (i % 3), .001, (math.cos(a) * (.07 + i * .008), math.sin(a) * (.07 + i * .008), z + .002), Mat("paint", "8ac0d8"), (90, 0, 0), sides=12, bevel=0, fine=0 if i < 5 else 1)
    elif n == 3:
        s = Mat("paint", "2a6a4a")
        k.cyl(.030, .001, (.045, .165, z), s, (90, 0, 0), sides=16, bevel=0)
        for p, r in (([(.03, .125), (-.01, .0)], .026), ([(.025, .11), (.09, .07), (.125, .11)], .012), ([(.02, .11), (-.05, .09), (-.08, .03)], .012), ([(-.01, .0), (.06, -.05), (.04, -.14), (.07, -.145)], .017), ([(-.01, .0), (-.05, -.08), (-.13, -.08), (-.14, -.055)], .017)):
            k.tube([(x, y + .02, z) for x, y in p], r, s, 7, flat=.05)
    else:
        for s in (-1, 1):
            k.cut([(s * x, y) for x, y in ((.02, .06), (.05, .12), (.085, .08), (.115, -.03), (.115, -.12), (.06, -.105), (.02, -.07))][::s], .001, (0, .03, z), Mat("paint", "d88a8a"))
            k.tube([(0, .10, z + .001), (s * .03, .06, z + .001), (s * .07, .0, z + .001)], .007, Mat("paint", "f0e0d8"), 5, flat=.2)
            k.tube([(s * .045, .04, z + .001), (s * .05, -.05, z + .001)], .004, Mat("paint", "f0e0d8"), 5, flat=.2, fine=1)
        k.tube([(0, .20, z + .001), (0, .10, z + .001)], .013, Mat("paint", "e8c8b8"), 7, flat=.2)


@f_("wait_table", 3)
def wait_table(k, n):
    """Low, with what people leave behind while they wait."""
    m = (WOOD.of("9a6a3c"), WHITE, CLOTH)[n]
    k.box((.80, .030, .46), (0, .40, 0), WOOD.of("9a6a3c") if n != 1 else WHITE, bevel=.006)
    for x in (-.35, .35):
        for z in (-.18, .18):
            rod(k, (x, .39, z), (x, 0, z), .016, CHROME if n == 1 else BLACK, 9)
    k.box((.72, .014, .38), (0, .16, 0), WOOD.of("9a6a3c") if n != 1 else GLASS, bevel=.002)
    for i in range(5):
        k.box((.21, .006, .28), (-.22 + (i % 3) * .035, .419 + i * .0062, .01 * (i % 2)), PAPER.of(("c84a3a", "3a6a9a", "e0b840", "4a8a5a", "e8e0d0")[(i + n) % 5]), (0, -14 + i * 9, 0), bevel=.001)
    if n != 1:
        k.box((.15, .012, .10), (-.21, .449, .0), PAPER, (0, 20, 0), bevel=.001, fine=1)
    k.lathe([(0, 0), (.028, 0), (.038, .10), (.040, .104), (.036, .10), (.034, .07), (0, .07)], (.16, .416, .08), PAPER, sides=18)
    k.box((.24, .085, .12), (.24, .458, -.10), Mat("cardboard", ("7ab0c8", "c89ab0", "9ab87a")[n]), (0, 8, 0), bevel=.004)
    k.soft((.07, .07, .05), (.24, .515, -.10), Mat("paper", "f4f2ec"), puff=.2, round_=.3, rough=.012, n=6)
    for i in range(4):
        k.box((.22, .005, .29), (.05 + i * .02, .171 + i * .0055, 0), PAPER.of(("d8c8a8", "8a9ab0")[i % 2]), (0, i * 7, 0), bevel=.001, fine=1)
