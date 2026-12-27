"""What galleries, gyms and bakeries were short of. Standing things: origin on the floor in the middle, front +z."""
import math

from kit import A, B, CARD, CAST, CERAMIC, CHROME, CONCRETE, FABRIC, PAPER, PLASTIC, ROOMWOOD, RUBBER, STEEL, STONE, WOOD, ZINC, Mat
from .house import f_
from .rough import WHITE
from .tools import BRASS, TAU, rod

BLACK = PLASTIC.of("17181a")
VINYL = Mat("vinyl", "1c1c1e")
CRUST = Mat("crust", "f0d8a8")


@f_("sculpture", 7)
def sculpture(k, n):
    """On a plinth, with its card: a knot, a stack of stones, a heron, a wave, a head nobody finished, rods, a buoy sawn in half."""
    h = (.92, .70, .60, .92, 1.0, .50, .62)[n]
    k.box((.52, h, .52), (0, h / 2, 0), WHITE, bevel=.004)
    k.pane(.09, .06, (.18, h - .10, .2615), None, mat=PAPER, fine=1)
    k.push((0, h, 0))
    if n == 0:
        p = []
        for i in range(64):
            a = TAU * i / 64
            r = .125 + .055 * math.cos(3 * a)
            p.append((r * math.cos(2 * a), .23 + r * math.sin(2 * a), .055 * math.sin(3 * a)))
        k.tube(p, .032, BRASS, 12, close=True)
        k.cyl(.07, .03, (0, .015, 0), CAST, sides=20)
    elif n == 1:
        y = 0
        for i, (r, q, c) in enumerate(((.20, .45, "8a8880"), (.16, .55, "6a6c6e"), (.13, .5, "a8a294"), (.10, .62, "5a5650"), (.06, .8, "b8b0a0"))):
            k.ball(r, (k.r.uniform(-.02, .02), y + r * q, k.r.uniform(-.02, .02)), STONE.of(c), 20, squash=(1, q, .88))
            y += 2 * r * q - .008
    elif n == 2:
        for s in (-1, 1):
            k.tube([(s * .025, 0, .02), (s * .03, .30, -.01), (s * .02, .52, .0)], .007, CAST, 7)
        k.ball(.12, (0, .60, -.02), CAST, 18, squash=(.62, .62, 1.35))
        k.tube([(0, .62, .10), (0, .74, .20), (0, .86, .13), (0, .98, .14), (0, 1.04, .20)], [.045, .028, .020, .018, .026], CAST, 10)
        k.tube([(0, 1.04, .20), (0, 1.02, .40)], [.016, .002], BRASS, 7)
        k.tube([(0, .60, -.14), (0, .50, -.28)], [.05, .01], CAST, 8, flat=.4)
    elif n == 3:
        for i in range(9):
            t = i / 8
            k.tube([(-.24, .01, -.12 + t * .24), (-.08, .10 + .30 * math.sin(t * 2.6 + .3), -.12 + t * .24), (.08, .34 + .12 * math.cos(t * 4), -.12 + t * .24), (.20, .22 + .1 * t, -.12 + t * .24), (.17, .15 + .08 * t, -.12 + t * .24)], .012, Mat("plastic", "2a7a9a"), 7)
        k.box((.50, .012, .30), (0, .006, 0), WHITE, bevel=.003)
    elif n == 4:
        k.box((.20, .10, .18), (0, .05, 0), STONE.of("cfc8b8"), (0, 12, 0), bevel=.012)
        k.tube([(0, .08, -.02), (0, .20, .0)], [.065, .055], STONE.of("d8d0c0"), 14)
        k.ball(.115, (0, .33, .01), STONE.of("d8d0c0"), 22, squash=(.80, 1.22, 1.0))
        for i in range(5):                            # chisel marks where a face would be
            k.box((.14, .012, .03), (0, .25 + i * .042, .108 - abs(i - 2) * .008), STONE.of("b8b0a0"), (0, 0, k.r.uniform(-16, 16)), bevel=.003, fine=1)
    elif n == 5:
        for i in range(17):
            a, r = i * 2.4, .035 + .045 * math.sqrt(i)
            top = .75 + .55 * math.sin(i * 1.7) ** 2
            rod(k, (math.cos(a) * r, 0, math.sin(a) * r), (math.cos(a) * r * 1.35, top, math.sin(a) * r * 1.35), .0075, (CHROME, BRASS, STEEL)[i % 3], 7)
            k.ball(.018, (math.cos(a) * r * 1.35, top, math.sin(a) * r * 1.35), PLASTIC.of(("c83a2a", "e8b83a", "2a6ab0")[i % 3]), 10)
    else:
        k.lathe([(0, 0), (.20, .02), (.235, .14), (.20, .30), (.10, .44), (.03, .52), (0, .53)], (0, .02, 0), Mat("paint", "b83a22"), sides=26, arc=180)
        k.box((.44, .30, .004), (0, .17, 0), Mat("paint", "e8b83a"), bevel=0)
        k.box((.20, .16, .004), (0, .38, 0), Mat("paint", "e8b83a"), bevel=0)
        k.tube([(math.cos(a) * .03, .57 + math.sin(a) * .03, 0) for a in [TAU * i / 14 for i in range(14)]], .007, STEEL, 6, close=True)
    k.pop()


@f_("museum_bench", 3)
def museum_bench(k, n):
    """To sit down in front of a picture."""
    if n == 0:
        for i in range(7):
            k.box((1.60, .045, .058), (0, .435, -.21 + i * .07), WOOD.of("b08a5a"), bevel=.004)
        for s in (-1, 1):
            k.tube([(s * .62, .41, -.20), (s * .62, .02, -.20), (s * .62, .02, .20), (s * .62, .41, .20)], .016, STEEL, 8)
    elif n == 1:
        k.soft((1.60, .15, .50), (0, .40, 0), Mat("leather", "2a1c14"), puff=.10, round_=.25, n=10)
        for i in range(9):
            k.ball(.012, (-.64 + i * .16, .478, 0), BLACK, 8, fine=1, half=True)
        k.box((1.40, .05, .36), (0, .31, 0), WOOD.of("3a2416"), bevel=.004)
        for x in (-.60, .60):
            k.box((.05, .29, .34), (x, .145, 0), WOOD.of("3a2416"), bevel=.004)
    else:
        k.box((1.60, .10, .48), (0, .40, 0), CONCRETE, bevel=.008)
        for x in (-.52, .52):
            k.box((.16, .35, .40), (x, .175, 0), CONCRETE.shade(.85), bevel=.008)
    if n == 0:                                        # somebody left the catalogue
        k.box((.20, .012, .26), (.45, .465, .02), PAPER.of("d8c8b0"), (0, 18, 0), bevel=.002, fine=1)


@f_("cable_rig", 2)
def cable_rig(k, n):
    """Two stacks of plates with pulleys between them; the other one is a rack to squat in."""
    frame = Mat("paint", "2a2d31" if n == 0 else "a82a20")
    if n == 0:
        for s in (-1, 1):
            for z in (-.20, .20):
                k.box((.06, 2.16, .06), (s * .98, 1.08, z), frame, bevel=.006)
            k.box((.34, .06, .62), (s * .90, .03, 0), frame, bevel=.006)
            for i in range(14):
                k.box((.22, .040, .13), (s * .98, .11 + i * .045, 0), CAST, bevel=.004, fine=0 if i % 3 == 0 else 1)
            k.box((.02, .010, .06), (s * .98, .11 + 6 * .045, .075), PLASTIC.of("e8c030"), bevel=.002, fine=1)
            for x in (-.06, .06):
                rod(k, (s * .98 + x, .08, 0), (s * .98 + x, 2.08, 0), .008, CHROME, 7)
            for y in (1.95, .30):
                k.cyl(.060, .022, (s * .86, y, 0), BLACK, (90, 0, 0), sides=20)
            rod(k, (s * .86, 1.95, .02), (s * .86, 1.42, .03), .003, BLACK, 5)
            k.tube([(s * .86 - .06, 1.32, .03), (s * .86, 1.42, .03), (s * .86 + .06, 1.32, .03)], .005, CHROME, 6)
            rod(k, (s * .86 - .065, 1.32, .03), (s * .86 + .065, 1.32, .03), .015, RUBBER, 9)
        k.box((2.02, .08, .08), (0, 2.14, 0), frame, bevel=.008)
        for s in (-1, 1):                             # a bar to pull oneself up on
            k.tube([(s * .10, 2.12, .02), (s * .20, 2.04, .10), (s * .46, 1.98, .10)], .015, CHROME, 8)
        k.box((.70, .05, .008), (0, 2.14, .044), WHITE, bevel=.001, fine=1)
        return
    for s in (-1, 1):
        for z in (-.42, .42):
            k.box((.07, 2.16, .07), (s * .60, 1.08, z), frame, bevel=.006)
        k.box((.07, .07, 1.10), (s * .60, .035, 0), frame, bevel=.006)
        k.box((.06, .06, .80), (s * .60, 2.13, 0), frame, bevel=.006)
        k.tube([(s * .60, .62, -.40), (s * .60, .62, .40)], .020, CHROME, 9)
        k.box((.05, .10, .12), (s * .60, 1.36, .50), BLACK, bevel=.006)
        for i in range(16):
            k.cyl(.011, .002, (s * .60, .5 + i * .09, .4555), BLACK, (90, 0, 0), sides=8, bevel=0, fine=2)
        for i, (r, w) in enumerate(((.225, .045), (.225, .045), (.17, .03))):
            k.cyl(r, w, (s * (.79 + i * .05), 1.45, .52), CAST, (0, 0, 90), sides=28, bevel=.008)
        k.cyl(.05, .20, (s * .74, .34, -.44), STEEL, (0, 0, 90), sides=12)
        k.cyl(.20, .05, (s * .72, .40, -.44), CAST, (0, 0, 90), sides=26, bevel=.008)
    rod(k, (-1.0, 1.45, .52), (1.0, 1.45, .52), .0145, CHROME, 12)
    for z in (-.42, .42):
        rod(k, (-.60, 2.10, z), (.60, 2.10, z), .017, CHROME, 10)
    k.box((1.10, .014, .82), (0, .007, .02), RUBBER, bevel=.002)


@f_("rowing_machine", 2)
def rowing_machine(k, n):
    """A rower, or a bike that goes nowhere."""
    if n == 0:
        k.box((.09, .06, 1.35), (0, .30, .28), CHROME, bevel=.008)
        k.cyl(.27, .10, (0, .33, -.62), BLACK, (0, 0, 90), sides=30, bevel=.012)
        for i in range(12):
            a = TAU * i / 12
            k.box((.104, .10, .012), (0, .33 + math.sin(a) * .18, -.62 + math.cos(a) * .18), PLASTIC.of("3a3d42"), (-math.degrees(a), 0, 0), bevel=.002, fine=1)
        k.soft((.28, .06, .24), (0, .40, .52), VINYL, puff=.2, round_=.4, n=6)
        for s in (-1, 1):
            k.box((.11, .012, .28), (s * .13, .27, -.27), BLACK, (48, 0, 0), bevel=.004)
            k.box((.12, .035, .010), (s * .13, .29, -.25), PLASTIC.of("c8c8c4"), (48, 0, 0), bevel=.003, fine=1)
            k.box((.24, .04, .05), (s * .12, .02, -.62), BLACK, bevel=.006)
            k.tube([(s * .04, .28, .92), (s * .16, .015, .95)], .016, CHROME, 7)
        k.tube([(0, .45, -.55), (0, .85, -.42)], .016, CHROME, 8)
        k.box((.20, .15, .03), (0, .92, -.40), BLACK, (-18, 0, 0), bevel=.008)
        k.box((.13, .08, .004), (0, .925, -.382), Mat("plastic", "7ad0a0", glow=.8), (-18, 0, 0), bevel=0)
        rod(k, (-.23, .46, -.33), (.23, .46, -.33), .014, RUBBER, 9)
        return
    for z in (-.42, .46):
        rod(k, (-.26, .03, z), (.26, .03, z), .028, BLACK, 10)
    k.box((.07, .07, .86), (0, .07, .02), STEEL.of("9a9ea2"), bevel=.01)
    k.cyl(.23, .035, (0, .36, -.30), CHROME, (0, 0, 90), sides=30, bevel=.006)
    k.box((.09, .30, .52), (0, .36, -.02), PLASTIC.of("a82a20"), bevel=.03)
    k.tube([(0, .30, .22), (0, .86, .34)], .026, CHROME, 10)
    k.soft((.20, .07, .27), (0, .90, .34), VINYL, puff=.3, round_=.5, n=6)
    k.tube([(0, .30, -.30), (0, 1.02, -.44)], .026, CHROME, 10)
    k.tube([(-.23, 1.10, -.22), (-.23, 1.09, -.40), (0, 1.04, -.44), (.23, 1.09, -.40), (.23, 1.10, -.22)], .015, RUBBER, 8)
    k.box((.15, .10, .03), (0, 1.16, -.46), BLACK, (-28, 0, 0), bevel=.006)
    for s in (-1, 1):
        rod(k, (s * .06, .33, -.02), (s * .07, .33 + s * .15, -.02), .010, CHROME, 7)
        k.box((.09, .022, .08), (s * .12, .33 + s * .15, -.02), BLACK, bevel=.004)


@f_("bread_rack", 3)
def bread_rack(k, n):
    """Loaves in baskets, baguettes standing, trays of buns. Its back at z -0.24."""
    frame = (WOOD.of("6a4526"), CAST, ROOMWOOD)[n]
    for s in (-1, 1):
        k.box((.05, 2.0, .44), (s * .775, 1.0, 0), frame, bevel=.006)
    k.box((1.52, 1.90, .02), (0, 1.03, -.215), frame.shade(.8), bevel=.002)
    k.box((1.66, .14, .46), (0, 2.02, 0), frame, bevel=.010)
    k.box((1.55, .10, .42), (0, .05, 0), frame.shade(.8), bevel=.004)
    r = k.r
    for j, y in enumerate((.42, .84, 1.24, 1.62)):
        k.push((0, y, .02), (12, 0, 0))
        k.box((1.50, .022, .40), (0, 0, 0), WOOD.of("a87c4a"), bevel=.003)
        k.box((1.50, .050, .016), (0, .022, .20), WOOD.of("a87c4a"), bevel=.003)
        kind = (j + n) % 4
        if kind == 0:                                 # round loaves, cut across the top
            for i in range(6):
                x = -.62 + i * .248
                c = CRUST.shade(r.uniform(.75, 1.1))
                k.ball(.105, (x, .055, .02 + r.uniform(-.02, .02)), c, 14, squash=(1, .66, 1))
                for a in (-1, 0, 1):
                    k.box((.11, .008, .010), (x, .122 - abs(a) * .010, .02 + a * .04), Mat("crust", "ecd8b0"), (0, 20, 0), bevel=.002, fine=1)
        elif kind == 1:                               # long ones side by side
            for i in range(9):
                x = -.66 + i * .165
                c = CRUST.shade(r.uniform(.8, 1.1))
                k.tube([(x, .045, -.17), (x + .008, .060, 0), (x, .045, .17)], [.030, .048, .028], c, 9, flat=.85)
        elif kind == 2:                               # buns on a tray
            for i in range(24):
                k.ball(.052, (-.66 + (i % 12) * .12, .040, -.07 + (i // 12) * .14), CRUST.shade(r.uniform(.9, 1.2)), 10, squash=(1, .72, 1), fine=0 if i % 2 == 0 else 1)
        else:                                         # tins, sliced and bagged
            for i in range(7):
                x = -.62 + i * .207
                k.soft((.12, .13, .30), (x, .078, 0), CRUST.shade(r.uniform(.6, 1.05)), puff=.22, round_=.35, n=6)
                k.box((.05, .035, .002), (x, .07, .158), CARD.of(("c83a2a", "e8e0cc", "2a5a3a")[i % 3]), bevel=0, fine=1)
        k.pop()
        for i in range(3):                            # what it is and what it costs
            k.box((.10, .055, .003), (-.48 + i * .48, y - .012, .235), PLASTIC.of("1c1e1c"), (-8, 0, 0), bevel=.001, fine=1)
            k.box((.06, .006, .002), (-.48 + i * .48, y - .004, .238), WHITE, (-8, 0, 0), bevel=0, fine=2)
