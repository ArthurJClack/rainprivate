"""What makes a bathroom one (src/interiors/plan.gd `_bath`, `wet` in data/interiors/decor.json). Standing things: origin on the
floor in the middle, front +z. What hangs on a wall: origin at the middle of its back."""
import math

from kit import BAG, CERAMIC, CHROME, FABRIC, GLASS, KNIT, PLASTIC, ROOMWOOD, STEEL, WOOD, Mat
from .house import cloth_wall, f_
from .rough import WHITE
from .tools import BRASS, TAU, rod

TOWELS = ("4a7a8a", "d8d0bc", "9a4a42", "6a8a62", "e0dcd0", "c89a4a")
MIRROR = Mat("chrome", "c4d0d4", wear=0)


def bottle(k, x, y, z, r, h, color, fine=0):
    k.lathe([(0, 0), (r, 0), (r * 1.03, h * .74), (r * .45, h * .86), (r * .45, h), (0, h)], (x, y, z), PLASTIC.of(color), sides=14, fine=fine)


def rolled(k, x, y, z, r, long, color, fine=0):
    """A towel rolled up, lying along z."""
    m = KNIT.of(color)
    k.cyl(r, long, (x, y + r, z), m, (90, 0, 0), sides=18, bevel=r * .18, fine=fine)
    k.tube([(x + math.cos(a) * r * (.78 - a * .035), y + r + math.sin(a) * r * (.78 - a * .035), z + long / 2 + .001) for a in [i * .55 for i in range(26)]], .0035, m.shade(.6), 4, fine=1)


@f_("shower_rail", 6)
def shower_rail(k, n):
    """Goes around a tub of 1.65 x 0.75 that stands in the middle with its back to a wall: the head, the rail, a curtain drawn to
    one end; the last one is a pane of glass instead."""
    m = BRASS if n == 3 else CHROME
    back = -.385
    # The pipe up the wall, the mixer and the head.
    rod(k, (-.45, .95, back + .035), (-.45, 2.02, back + .035), .011, m, 10)
    k.tube([(-.45, 2.02, back + .035), (-.45, 2.09, back + .06), (-.45, 2.09, back + .22), (-.45, 2.05, back + .27)], .011, m, 10)
    k.lathe([(0, .03), (.02, .03), (.028, .012), (.085, .004), (.085, -.006), (0, -.006)], (-.45, 2.035, back + .275), m, (-18, 0, 0), sides=26)
    for i in range(10):
        a = TAU * i / 10
        k.cyl(.005, .004, (-.45 + math.cos(a) * .055, 2.024, back + .275 + math.sin(a) * .055), PLASTIC, sides=6, bevel=0, fine=2)
    k.cyl(.022, .20, (-.45, .97, back + .045), m, (0, 0, 90), sides=16)
    for s in (-1, 1):
        k.cyl(.027, .045, (-.45 + s * .12, .97, back + .045), m, (0, 0, 90), sides=16)
        k.cyl(.030, .010, (-.45, (1.25, 1.85)[s > 0], back + .006), m, (90, 0, 0), sides=16, fine=1)
    # A caddy on the pipe.
    for y in (1.36, 1.44):
        k.tube([(-.56, y, back + .03), (-.56, y, back + .13), (-.34, y, back + .13), (-.34, y, back + .03)], .003, m, 5, fine=1)
    k.box((.22, .004, .10), (-.45, 1.36, back + .08), m, bevel=0)
    for i, (r, h, c) in enumerate(((.026, .17, "2f8a7a"), (.024, .15, "e8e4da"), (.022, .13, "c8602a"))):
        bottle(k, -.52 + i * .068, 1.362, back + .08, r, h, c, 1)
    if n == 5:
        k.box((.80, 1.42, .008), (-.40, 1.30, .335), GLASS, bevel=.001)
        for x, w in ((-.80, .02), (0, .012)):
            k.box((w, 1.44, .022), (x, 1.30, .335), CHROME, bevel=.002)
        k.box((.80, .016, .022), (-.40, .588, .335), CHROME, bevel=.002)
        k.tube([(0, 2.00, .335), (0, 2.02, 0), (0, 2.02, back)], .008, CHROME, 8)
        return
    front = .435
    y = 2.0
    k.tube([(-.80, y, back), (-.80, y, front - .08), (-.775, y, front - .02), (-.72, y, front), (.72, y, front), (.775, y, front - .02), (.80, y, front - .08), (.80, y, back)], .0115, m, 9)
    for s in (-1, 1):
        k.cyl(.028, .010, (s * .80, y, back + .005), m, (90, 0, 0), sides=16)
    cloth, folds, wide, x = [(BAG.of("dfe6e6"), 7, .50, -.47), (FABRIC.of("3a6a7a"), 6, .46, -.49), (FABRIC.of("e6dfcf"), 9, .85, -.30),
                             (FABRIC.of("a84a3a"), 6, .44, .52), (BAG.of("d8c878"), 7, .36, .56)][n]
    k.push((0, y - .035, front))
    cloth_wall(k, wide, 1.80, folds, .034, cloth, (x, 0, 0), .03)
    for i in range(folds + 1):
        q = x - wide / 2 + wide * (i + .5) / (folds + 1)
        k.tube([(q, .028 + math.cos(a) * .024, math.sin(a) * .024) for a in [TAU * j / 9 for j in range(9)]], .0025, m, 4, close=True, fine=1)
    k.pop()


@f_("bath_mat", 5)
def bath_mat(k, n):
    """In front of the tub, tufted."""
    c = ("d8d4c8", "3a6a7a", "9a4a42", "c8c0a8", "5a6a5a")[n]
    w, d = (.80, .50) if n != 3 else (.66, .66)
    num = 36
    if n == 3:
        o = [(math.cos(TAU * i / num) * .33, math.sin(TAU * i / num) * .33) for i in range(num)]
    else:
        o = k.rounded(w, d, .05, 4)
    k.cut(o, .014, (0, .007, 0), KNIT.of(c), (-90, 0, 0), .005)
    if n == 3:
        for r, q in ((.27, "8a5a3a"), (.18, "e0dcd0"), (.09, "8a5a3a")):
            k.tube([(math.cos(TAU * i / 26) * r, .014, math.sin(TAU * i / 26) * r) for i in range(26)], .012, KNIT.of(q), 5, close=True, flat=.5)
        return
    many = 9 if n != 1 else 6
    for i in range(many):                             # rows of tufts, or a border of another color
        z = -d / 2 + d * (i + .5) / many
        q = KNIT.of(c).shade(1.25 if i % 2 else .82) if n != 4 else KNIT.of(("e0dcd0", c)[i % 2])
        k.box((w - .07, .010, d / many * .72), (0, .016, z), q, bevel=.004, fine=0 if i % 2 else 1)


@f_("bath_shelf", 4)
def bath_shelf(k, n):
    """Towels, bottles, a plant, a candle. The last one is a mirror with a shelf under it."""
    if n == 3:
        k.cut(k.rounded(.46, .62, .06), .014, (0, .10, .007), CHROME, bevel=.003)
        k.cut(k.rounded(.44, .60, .055), .002, (0, .10, .0155), MIRROR)
    y0 = -.10 if n != 3 else -.28
    board = [ROOMWOOD, WOOD.of("e0dacb"), WHITE, WHITE][n]
    for j in range(1 if n in (2, 3) else 2):
        y = y0 + j * .30
        k.box((.56, .020 if n < 2 else .008, .17), (0, y, .092), board, bevel=.003)
        for s in (-1, 1):
            k.tube([(s * .22, y - .10, .008), (s * .22, y - .012, .008), (s * .22, y - .012, .15)], .006, BRASS if n == 1 else CHROME, 6)
    y = y0 + (.010 if n < 2 else .004)
    if n < 2:
        for i, c in enumerate((TOWELS[0], TOWELS[1], TOWELS[0]) if n == 0 else (TOWELS[4], TOWELS[2], TOWELS[2])):
            rolled(k, -.19 + (i % 2) * .105 if i < 2 else -.137, y + (0 if i < 2 else .086), .095, .050, .15, c)
        for i, (r, h, c) in enumerate(((.026, .16, "e8e4da"), (.022, .12, "8a4a6a"), (.028, .10, "d8a03a"))):
            bottle(k, .06 + i * .075, y, .08 + (i % 2) * .03, r, h, c)
        y += .30
    k.lathe([(0, 0), (.030, 0), (.042, .065), (.038, .068), (.030, .02), (0, .02)], (-.19, y, .09), CERAMIC, sides=18)
    for i in range(9):
        a = i * 2.4
        k.tube([(-.19, y + .05, .09), (-.19 + math.cos(a) * .03, y + .11, .09 + math.sin(a) * .03), (-.19 + math.cos(a) * .085, y + .10 - (i % 3) * .04, .09 + math.sin(a) * .06)], [.004, .007, .001], Mat("leaf", "4d7a3a"), 4, flat=.4, fine=0 if i % 2 else 1)
    k.cyl(.032, .06, (.0, y + .03, .09), Mat("plastic", "e8dcc0", wear=0), sides=18, bevel=.004)
    k.cyl(.0015, .012, (.0, y + .066, .09), PLASTIC, sides=4, bevel=0, fine=2)
    k.lathe([(0, 0), (.032, 0), (.034, .08), (.031, .08), (.029, .006), (0, .006)], (.12, y, .09), GLASS, sides=16)
    for i, c in enumerate(("c83a4a", "3a8ac8")):
        rod(k, (.112 + i * .012, y + .01, .09), (.095 + i * .05, y + .175, .085 + i * .02), .0035, PLASTIC.of(c), 6)
        k.box((.009, .026, .013), (.0935 + i * .053, y + .185, .085 + i * .02), WHITE, bevel=.002, fine=1)
    k.box((.075, .022, .05), (.215, y + .011, .09), Mat("ceramic", "a8c4a0"), (0, 12, 0), bevel=.009)


@f_("robe_hooks", 3)
def robe_hooks(k, n):
    """A robe and a towel on hooks, a ring with one towel, a radiator to dry them on."""
    if n == 1:
        k.cyl(.028, .012, (0, .10, .006), BRASS, (90, 0, 0), sides=18)
        k.tube([(math.cos(a) * .085, .02 + math.sin(a) * .085, .03) for a in [TAU * i / 24 for i in range(24)]], .006, BRASS, 7, close=True)
        for z, h in ((.045, .44), (.018, .38)):
            cloth_wall(k, .24, h, 3, .010, KNIT.of(TOWELS[3]), (0, -.055, z), .02)
        k.box((.24, .020, .040), (0, -.056, .031), KNIT.of(TOWELS[3]), bevel=.009)
        return
    if n == 2:
        for s in (-1, 1):
            rod(k, (s * .25, -.42, .06), (s * .25, .42, .06), .014, CHROME, 10)
            for y in (-.36, .36):
                rod(k, (s * .25, y, 0), (s * .25, y, .06), .008, CHROME, 8)
        for i in range(11):
            rod(k, (-.25, -.36 + i * .072, .06), (.25, -.36 + i * .072, .06), .009, CHROME, 8, fine=0 if i % 2 == 0 else 1)
        for y, w, h, c in ((.30, .40, .40, TOWELS[1]), (-.12, .34, .26, TOWELS[0])):
            cloth_wall(k, w, h, 2, .006, KNIT.of(c), (0, y, .083))
            k.box((w, .018, .055), (0, y + .002, .060), KNIT.of(c), bevel=.008)
        return
    k.box((.52, .07, .018), (0, .30, .009), ROOMWOOD, bevel=.004)
    for x in (-.18, 0, .18):
        k.tube([(x, .30, .018), (x, .285, .055), (x, .31, .068)], .006, CHROME, 7)
        k.ball(.010, (x, .312, .068), CHROME, 8)
    robe = FABRIC.of("e4dece")
    cloth_wall(k, .30, .98, 4, .026, robe, (-.13, .285, .055), -.10)
    for s in (-1, 1):
        k.tube([(-.13 + s * .09, .25, .055), (-.13 + s * .17, .10, .060), (-.13 + s * .175, -.28, .062)], [.038, .050, .056], robe.shade(.95), 9, flat=.55)
    k.box((.36, .040, .012), (-.13, -.20, .098), robe.shade(.8), bevel=.004)
    k.tube([(-.10, -.20, .104), (-.09, -.36, .106), (-.085, -.44, .104)], .012, robe.shade(.8), 6, flat=.4)
    cloth_wall(k, .20, .55, 3, .018, KNIT.of(TOWELS[2]), (.18, .28, .055), -.04)


@f_("bath_bits", 4)
def bath_bits(k, n):
    """A brush in its pot, a plunger, a scale, a bin with a pedal."""
    if n == 0:
        k.lathe([(0, 0), (.055, 0), (.050, .12), (.040, .14), (.036, .14), (.044, .02), (0, .02)], (0, 0, 0), CERAMIC, sides=20)
        rod(k, (0, .05, 0), (.02, .40, 0), .008, CHROME, 8)
        k.ball(.013, (.02, .405, 0), CHROME, 10)
    elif n == 1:
        k.lathe([(.075, 0), (.078, .02), (.060, .06), (.030, .075), (.022, .11), (0, .11)], (0, 0, 0), Mat("rubber", "8a2a20"), sides=22)
        rod(k, (0, .10, 0), (0, .56, 0), .012, WOOD.of("c8a06a"), 10)
    elif n == 2:
        k.box((.30, .022, .28), (0, .022, 0), WHITE, bevel=.009)
        k.box((.28, .004, .20), (0, .035, .030), PLASTIC.of("4a5054"), bevel=.001)
        k.box((.10, .006, .045), (0, .035, -.100), PLASTIC.of("8aa890"), bevel=.001)
        for x in (-.11, .11):
            for z in (-.10, .10):
                k.cyl(.012, .012, (x, .006, z), PLASTIC, sides=8, bevel=0, fine=2)
    else:
        k.lathe([(0, .01), (.100, .01), (.105, .27), (.108, .275), (.100, .30), (.055, .325), (0, .330)], (0, 0, 0), STEEL.of("c8ccce"), sides=26)
        k.lathe([(.106, 0), (.107, .025), (.100, .026)], (0, 0, 0), PLASTIC, sides=26)
        k.box((.05, .010, .05), (0, .012, .125), PLASTIC, bevel=.003)
