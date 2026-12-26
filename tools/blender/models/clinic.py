"""A ward in a hospital, src/pop/ward.gd: the place of one bed with all that stands round it, and what waits along the walls."""
import math

from kit import CARD, CHROME, FABRIC, PAINT, PAPER, PLASTIC, RUBBER, STEEL, Mat
from .rough import WHITE, lay
from .shops import BLACK, crutches, f_, iv_stand
from .tools import HEAVY, TAU, rod

CREAM = PLASTIC.of("d9dcd6")
BLUE = PLASTIC.of("3f6d80")
CELL = FABRIC.of("a8c4cc")
WIRES = ("2a8a4a", "d8a01c", "b8281c", "2456a8")


def caster(k, at, r=.060, stop=True):
    x, y, z = at
    k.cyl(r, .030, (x, r, z), RUBBER, (0, 0, 90), sides=16, bevel=.004)
    k.cyl(r * .55, .034, (x, r, z), CREAM, (0, 0, 90), sides=12, bevel=.002, fine=1)
    k.box((.050, .018, r * 1.5), (x, r * 2.05, z), STEEL, bevel=.004)
    if stop:
        k.box((.044, .008, .050), (x, r * 1.75, z + r * 1.05), PLASTIC.of("b8281c"), (22, 0, 0), bevel=.002, fine=2)


def drapes(k, x, z0, z1, top, low, folds, m, deep=.045):
    """A curtain along z, its cloth falling in folds from hooks on a rail."""
    n = folds * (6, 4, 2)[k.lod]
    rows = ((top, .75), (top - .25, .85), ((top + low) / 2, 1.0), (low, 1.12))
    strips = []
    for y, wide in rows:
        line = []
        for i in range(n + 1):
            t = i / n
            line.append((x + deep * wide * math.sin(t * folds * TAU + (.4 if y < 1.0 else 0)), y, z0 + (z1 - z0) * t + .012 * math.sin(t * folds * TAU * 2)))
        strips.append(line)
    for flip in (0, 1):
        k.loft([[(px + .0015 * flip, y, z) for px, y, z in (s[::-1] if flip else s)] for s in strips], m, caps=False, close=False, angle=80)
    for i in range(folds + 1):
        z = z0 + (z1 - z0) * i / folds
        rod(k, (x, top, z), (x, top + .055, z), .002, CHROME, 4, fine=2)


def machine(k, at, look):
    """What beeps, on an arm: four curves, their numbers, knobs, the leads that go to the bed."""
    x, y, z = at
    k.box((.34, .27, .12), (x, y, z), PLASTIC.of("d4d8d4"), bevel=.014)
    k.box((.35, .014, .13), (x, y + .131, z), BLUE, bevel=.005, fine=1)
    k.pane(.285, .185, (x, y + .022, z + .0608), "heart_monitor", shine=1.2)
    for i in range(7):
        k.box((.026, .014, .006), (x - .118 + i * .039, y - .098, z + .062), PLASTIC.of("8a9694" if i != look else "c83a28"), bevel=.002, fine=1)
    k.tube([(x - .10, y + .135, z), (x - .09, y + .165, z), (x + .09, y + .165, z), (x + .10, y + .135, z)], .008, BLACK, 6, fine=1)
    for i in range(4):
        q = i * .022
        k.cyl(.007, .014, (x - .176, y - .06 + q * 1.4, z), PLASTIC.of(WIRES[i]), (0, 0, 90), sides=8, bevel=0, fine=2)
        k.tube([(x - .180, y - .06 + q * 1.4, z), (x - .26, y - .16 + q, z + .06), (x - .36, y - .22 + q, z + .13 + q), (x - .55, .640 + q * .3, z + .26 + q)], .0026, PLASTIC.of(WIRES[i]), 4, fine=0 if i % 2 == 0 else 1)


@f_("ward_bed", 4)
def ward_bed(k, n):
    """Made with corners, its blanket folded at the foot, stripped for the next one, slept in and got up from. Head at -z, whoever lies there
    is at x = -.25 with the back at .57."""
    X = -.25
    k.push((X, 0, 0))
    # What carries it: two frames, the scissors between them, four wheels that lock.
    for s in (-1, 1):
        k.box((.045, .060, 1.90), (s * .36, .360, 0), CREAM, bevel=.008)
        k.box((.035, .045, 1.50), (s * .30, .165, 0), CREAM, bevel=.006)
        k.tube([(s * .30, .175, -.55), (s * .33, .345, .05)], .018, STEEL, 8)
        k.tube([(s * .30, .175, .55), (s * .33, .345, -.05)], .018, STEEL, 8)
        for z in (-.86, .86):
            caster(k, (s * .38, 0, z))
            rod(k, (s * .38, .125, z), (s * .36, .345, z), .016, STEEL, 8)
    for z in (-.88, -.3, .3, .88):
        k.box((.72, .040, .050), (0, .360, z), CREAM, bevel=.006)
    k.cyl(.030, .42, (0, .240, .10), BLACK, (76, 0, 0), sides=12, fine=1)
    k.box((.16, .09, .12), (0, .215, -.34), PLASTIC.of("3a4246"), bevel=.012, fine=1)
    k.box((.84, .025, 1.90), (0, .400, 0), CREAM, bevel=.006)
    # The mattress. A sheet tucked round it, or only its blue skin.
    skin = Mat("vinyl", "4f7f92")
    k.box((.86, .150, 1.90), (0, .488, 0), skin if n == 2 else WHITE, bevel=.030)
    if n == 2:
        k.box((.862, .006, 1.902), (0, .488, 0), skin.shade(.75), bevel=0, fine=1)
        k.box((.40, .012, .50), (.05, .571, .35), FABRIC.of("e4e8ea"), (0, 6, 0), bevel=.004)
        for i in range(3):
            k.box((.39 - i * .01, .022, .29), (.05, .588 + i * .022, .36), [WHITE, CELL, WHITE][i], (0, 6 + i * 2, 0), bevel=.007)
    else:
        for z in (-.58, -.1, .5):
            k.tube([(-.36, .5645, z), (-.12, .5665, z + .03), (.14, .5655, z - .02), (.37, .5645, z + .015)], .004, WHITE.shade(.92), 4, fine=2)
        k.soft((.60, .110, .36), (0, .600, -.720), FABRIC.of("f0f2f4"), puff=.42, round_=.35, n=9)
        k.box((.012, .06, .34), (.292, .598, -.72), FABRIC.of("d8dee2"), bevel=.004, fine=2)
    if n == 0:
        k.box((.900, .018, 1.12), (0, .570, .37), CELL, bevel=.007)
        k.box((.902, .022, .16), (0, .574, -.13), WHITE, bevel=.008)
        for s in (-1, 1):
            k.box((.012, .155, 1.10), (s * .444, .490, .38), CELL, bevel=.004)
        for i in range(7):
            k.box((.896, .0012, .006), (0, .5796, .02 + i * .145), CELL.shade(.86), bevel=0, fine=2)
    elif n == 1:
        for i in range(3):
            k.box((.80 - i * .012, .026, .34 - i * .012), (0, .578 + i * .0265, .70), FABRIC.of("4a7484") if i != 1 else FABRIC.of("56808f"), (0, i * .8, 0), bevel=.010)
    elif n == 3:
        lay(k, .92, .80, .060, CELL, (.06, .566, .52), 14, 1.0, 16, 14)
        k.box((.32, .004, .22), (-.18, .572, -.32), PAPER, (0, 16, 0), bevel=0, fine=1)
    # Boards at both ends, in a frame; what hangs on the one at the foot.
    for z, low, high in ((-.985, .40, .88), (.985, .32, .67)):
        k.box((.80, high - low, .022), (0, (low + high) / 2, z), PLASTIC.of("cfd6d2"), bevel=.010)
        k.box((.62, (high - low) * .55, .026), (0, (low + high) / 2 + .02, z), PLASTIC.of("7fa3a8"), bevel=.008, fine=1)
        k.tube([(-.43, low - .03, z), (-.43, high - .02, z), (-.40, high + .025, z), (.40, high + .025, z), (.43, high - .02, z), (.43, low - .03, z)], .017, CREAM, 10, least=6)
    k.push((.18, .500, 1.012))
    k.box((.215, .300, .006), (0, 0, 0), PLASTIC.of("3a4a52"), bevel=.003)
    k.box((.195, .262, .002), (0, -.010, .0042), PAPER, bevel=0)
    k.box((.08, .020, .010), (0, .138, .005), CHROME, bevel=.003, fine=1)
    for i in range(8):
        k.box((.15 - (i * 37 % 5) * .012, .004, .0006), (-.012, .085 - i * .024, .0056), PLASTIC.of("2a3a5a"), bevel=0, fine=2)
    k.pop()
    # Rails at its sides, one of them let down.
    for s in (-1, 1):
        d = -.235 if (s > 0 and n in (2, 3)) else 0.0
        for z0, z1 in ((-.84, -.16), (-.02, .52)) if n != 1 else ((-.84, .30),):
            y0, y1 = .600 + d, .790 + d
            k.tube([(s * .462, y0, z0 + .04), (s * .462, y1 - .04, z0), (s * .462, y1, z0 + .05), (s * .462, y1, z1 - .05), (s * .462, y1 - .04, z1), (s * .462, y0, z1 - .04)], .0135, CREAM, 8, least=5)
            k.tube([(s * .462, y0, z0 + .04), (s * .462, y0, z1 - .04)], .0135, CREAM, 8, least=5)
            k.tube([(s * .462, (y0 + y1) / 2, z0 + .012), (s * .462, (y0 + y1) / 2, z1 - .012)], .009, CREAM, 6)
            for z in (z0 + .12, z1 - .12):
                rod(k, (s * .455, y0, z), (s * .400, .370, z), .012, STEEL, 6)
        if d == 0.0:
            k.box((.016, .070, .130), (s * .480, .700, -.50), PLASTIC.of("e8ece8"), bevel=.006, fine=1)
            for i in range(4):
                k.box((.004, .016, .018), (s * .489, .715 - (i % 2) * .028, -.53 + (i // 2) * .05), BLUE, bevel=.002, fine=2)
    k.pop()
    # The drip beside it.
    k.push((.42, 0, -.80))
    iv_stand(k, 0)
    k.pop()
    # A cupboard for their things, and the machine over it.
    k.push((.78, 0, -.78))
    k.box((.42, .56, .40), (0, .345, 0), PLASTIC.of("dfe2dc"), bevel=.008)
    k.box((.45, .022, .43), (0, .636, 0), PLASTIC.of("b9a88c"), bevel=.008)
    k.box((.39, .130, .012), (0, .540, .203), PLASTIC.of("eceee8"), bevel=.005)
    k.box((.39, .330, .012), (0, .290, .203), PLASTIC.of("eceee8"), bevel=.005)
    for y in (.565, .415):
        k.tube([(-.06, y, .208), (-.055, y, .228), (.055, y, .228), (.06, y, .208)], .005, CHROME, 6)
    for x in (-.17, .17):
        for z in (-.15, .15):
            k.cyl(.030, .022, (x, .030, z), RUBBER, (0, 0, 90), sides=12, bevel=.003)
            rod(k, (x, .035, z), (x, .072, z), .009, STEEL, 6)
    rod(k, (0, .64, -.13), (0, .78, -.13), .018, CREAM, 8)
    k.box((.10, .05, .10), (0, .755, -.09), CREAM, bevel=.008)
    k.pop()
    machine(k, (.78, .905, -.84), n)
    # On it: water and a cup, flowers and a card, a tray with lunch, a book and glasses.
    top = .647
    if n in (0, 3):
        k.lathe([(0, 0), (.040, .002), (.045, .10), (.042, .135), (.038, .135), (.036, .012), (0, .010)], (.93, top, -.63), Mat("chrome", "cfe4ea", glass=True), sides=16)
        k.lathe([(0, .012), (.036, .013), (.039, .085), (0, .086)], (.93, top, -.63), Mat("chrome", "b8dce8"), sides=12, fine=1)
        k.lathe([(0, 0), (.024, .001), (.031, .075), (.029, .075), (.023, .006), (0, .006)], (.82, top, -.61), PLASTIC.of("e8e4dc"), sides=14)
        rod(k, (.815, top + .01, -.605), (.850, top + .125, -.600), .0028, PLASTIC.of("d84a3a"), 6, fine=1)
    if n in (1, 3):
        k.lathe([(0, 0), (.030, .001), (.036, .05), (.022, .11), (.030, .135), (.026, .135), (.018, .11), (0, .10)], (.63, top, -.64), Mat("ceramic", "4a7a9a"), sides=16)
        for i in range(8):
            a, q = TAU * i / 8, .030 + .035 * (i % 3) / 2
            end = (.63 + q * math.cos(a), top + .24 + .035 * (i % 2), -.64 + q * math.sin(a))
            k.tube([(.63, top + .11, -.64), end], .0022, FABRIC.of("3f6a34"), 4, fine=1)
            c = FABRIC.of(("e8b83a", "d8607a", "f0ece0")[i % 3])
            k.lathe([(0, -.010), (.014, -.004), (.024, .008), (.012, .010), (0, .004)], end, c, (20 * math.sin(a), 0, -20 * math.cos(a)), sides=9)
            k.ball(.007, (end[0], end[1] + .006, end[2]), FABRIC.of("7a4a1c"), 6, fine=2)
        for s in (-1, 1):
            k.box((.085, .115, .0012), (.76 + s * .018, top + .058, -.612), CARD.of("f2e4d8"), (-7, s * 24, 0), bevel=0)
    if n == 1:
        k.box((.150, .024, .210), (.87, top + .012, -.68), PAPER.of("2f5a48"), (0, 14, 0), bevel=.002)
        k.box((.140, .020, .205), (.874, top + .012, -.678), PAPER, (0, 14, 0), bevel=0, fine=2)
        for s in (-1, 1):
            k.tube([(.87 + s * .034 + .020 * math.cos(TAU * i / 10), top + .030, -.66 + .016 * math.sin(TAU * i / 10)) for i in range(11)], .0016, BLACK, 4, fine=1)
    if n == 3:
        k.box((.28, .010, .20), (.93, top + .006, -.80), PLASTIC.of("b8622a"), bevel=.004, fine=1)
    # A curtain on a rail that hangs from the ceiling, drawn back to the wall.
    for z in (-.90, .05, 1.0):
        rod(k, (1.08, 2.06, z), (1.08, 2.10, z), .006, CHROME, 6)
    k.tube([(1.08, 2.06, -1.0), (1.08, 2.06, 1.0)], .012, CHROME, 8, least=5)
    drapes(k, 1.08, -.98, (-.42, -.30, -.50, -.10)[n], 2.00, .28, 6, FABRIC.of(("4f8a88", "5a8296", "4f8a88", "7a9a86")[n]), .038)


@f_("gurney", 3)
def gurney(k, n):
    """Made up, folded down with an oxygen bottle under it, one for the ambulance in yellow."""
    fr = STEEL if n != 2 else PAINT.of("d8a818")
    y = .84
    for s in (-1, 1):
        k.tube([(s * .29, y, -.96), (s * .29, y, .96)], .018, fr, 10, least=6)
        k.tube([(s * .24, .19, -.72), (s * .24, .19, .72)], .016, fr, 8)
        for q in (-1, 1):
            k.tube([(s * .24, .19, q * .62), (s * .28, y - .01, q * -.42)], .015, fr, 8)
            caster(k, (s * .24, 0, q * .72), .075)
        k.tube([(s * .33, y + .04, -.45), (s * .33, y + .20, -.42), (s * .33, y + .20, .32), (s * .33, y + .04, .35)], .011, CHROME, 8)
        for z in (-.2, .1):
            rod(k, (s * .33, y + .03, z), (s * .33, y + .20, z), .008, CHROME, 6)
    for z in (-.96, -.4, .2, .96):
        rod(k, (-.29, y, z), (.29, y, z), .015, fr, 8)
    k.tube([(-.20, y, .96), (-.18, y + .06, 1.04), (.18, y + .06, 1.04), (.20, y, .96)], .013, BLACK, 8)
    rod(k, (0, .22, -.30), (0, y - .02, .10), .022, BLACK, 10, fine=1)
    pad = Mat("vinyl", "26343c") if n != 2 else Mat("vinyl", "b8421c")
    k.box((.56, .075, 1.24), (0, y + .058, .32), pad, bevel=.022)
    k.push((0, y + .020, -.30), (0 if n == 1 else 24, 0, 0))
    k.box((.56, .075, .64), (0, .038, -.33), pad, bevel=.022)
    k.soft((.40, .09, .24), (0, .115, -.48), FABRIC.of("eef0f2"), puff=.4, round_=.4, n=7)
    k.pop()
    if n == 0:
        k.box((.585, .012, 1.05), (0, y + .098, .40), WHITE, bevel=.005)
        k.box((.60, .016, .62), (0, y + .108, .55), CELL, bevel=.007)
    elif n == 1:
        k.cyl(.055, .50, (0, .275, .15), PAINT.of("2f7a4a"), (90, 0, 0), sides=18, bevel=.02)
        k.cyl(.020, .06, (0, .275, -.13), CHROME, (90, 0, 0), sides=10)
        k.cyl(.022, .012, (0, .305, -.14), WHITE, sides=12, fine=1)
        k.box((.40, .02, .60), (0, .205, .12), STEEL, bevel=.004)
        k.box((.32, .03, .26), (0, y + .108, .10), BLACK, (0, 8, 0), bevel=.008)
    for z in (-.12, .42) if n else ():
        k.tube([(-.30, y + .02, z), (-.27, y + .101, z), (.27, y + .101, z), (.30, y + .02, z)], .012, FABRIC.of("1c1e22"), 5, fine=0)
        k.box((.06, .012, .05), (.05, y + .115, z), PLASTIC.of("b8281c"), bevel=.003, fine=1)


@f_("crash_cart", 2)
def crash_cart(k, n):
    """Red for a heart that stops, blue for bandages."""
    c = PAINT.of("a8241c") if n == 0 else PAINT.of("2f6288")
    k.box((.62, .78, .46), (0, .52, 0), PLASTIC.of("dcdfd8"), bevel=.010)
    y = .160
    for i, h in enumerate((.20, .16, .13, .13, .10)):
        k.box((.575, h - .012, .016), (0, y + h / 2, .235), c, bevel=.006)
        k.box((.20, .012, .020), (0, y + h - .030, .248), CHROME, bevel=.004)
        k.box((.13, .026, .002), (-.19, y + h / 2 - .005, .2442), PAPER, bevel=0, fine=1)
        k.text(((("FLUIDS", "TUBES", "AIRWAY", "NEEDLES", "DRUGS"), ("SPLINTS", "GAUZE", "TAPE", "GLOVES", "SUTURES"))[n])[i], .013, (-.19, y + h / 2 - .005, .2455), BLACK, font=HEAVY, depth=0, fine=2)
        y += h
    k.box((.66, .022, .50), (0, .921, 0), PLASTIC.of("e8eae4"), bevel=.008)
    for s in (-1, 1):
        k.box((.62, .035, .012), (0, .945, s * .243), PLASTIC.of("e8eae4"), bevel=.004) if s < 0 else None
        for z in (-.17, .17):
            caster(k, (s * .24, 0, z), .055)
    k.tube([(.33, .80, -.15), (.385, .81, -.14), (.385, .81, .14), (.33, .80, .15)], .012, CHROME, 8)
    if n == 0:
        k.box((.32, .20, .26), (-.10, 1.032, -.04), PLASTIC.of("e0b020"), bevel=.018)
        k.pane(.13, .09, (-.17, 1.05, .0915), "heart_monitor", shine=1.0)
        for x in (.02, .045):
            k.cyl(.013, .012, (x, 1.07, .095), PLASTIC.of("b8281c") if x > .03 else BLACK, (90, 0, 0), sides=12, fine=1)
        for s in (-1, 1):
            k.box((.075, .035, .10), (-.10 + s * .085, 1.148, -.04), BLACK, bevel=.008)
            k.tube([(-.10 + s * .085, 1.165, -.08), (-.10 + s * .085, 1.195, -.06), (-.10 + s * .085, 1.195, -.02), (-.10 + s * .085, 1.165, 0)], .010, PLASTIC.of("b8281c"), 7)
        k.tube([(-.02, 1.15, -.10), (.10, 1.10, -.12), (.14, .96, -.08), (.09, .94, .02), (.06, .98, .05)], .005, BLACK, 5, fine=1)
        k.cyl(.050, .56, (-.38, .56, -.12), PAINT.of("2f7a4a"), sides=16, bevel=.02)
        k.cyl(.018, .06, (-.38, .87, -.12), CHROME, sides=10)
        for q in (.42, .70):
            k.box((.13, .025, .115), (-.36, q, -.12), CHROME, bevel=.004, fine=1)
    else:
        for i in range(3):
            k.box((.24, .055, .12), (-.17, .961 + i * .057, -.10), CARD.of(("8ab0c8", "e8e4dc", "8ac0a0")[i]), (0, (0, 4, -3)[i], 0), bevel=.002)
        k.sheet(.11, .06, lambda u, v: .012 + .010 * math.sin(u * 5) * math.cos(v * 4), (-.17, 1.105, -.10), FABRIC.of("7ab0d0"), nx=6, nz=4, fine=1)
        for i in range(4):
            k.lathe([(0, 0), (.036, 0), (.036, .045), (.014, .045), (.014, .002), (0, .002)], (.07 + (i % 2) * .08, .932 + (i // 2) * .046, -.12), FABRIC.of("efeade"), sides=16)
        k.lathe([(0, 0), (.032, 0), (.032, .12), (.012, .135), (.012, .15), (0, .15)], (.21, .932, .06), PLASTIC.of("7a3a1c"), sides=14)
        k.box((.16, .010, .11), (0, .938, .10), STEEL, bevel=.004)
        for i in range(3):
            rod(k, (-.05 + i * .035, .948, .06), (-.045 + i * .035, .948, .145), .0035, CHROME, 5, fine=1)


@f_("linen_cart", 2)
def linen_cart(k, n):
    """Clean sheets on shelves; the bag they go into afterwards."""
    if n == 0:
        for x in (-.42, .42):
            for z in (-.24, .24):
                rod(k, (x, .13, z), (x, 1.50, z), .014, CHROME, 8)
                caster(k, (x, 0, z), .060, False)
        for y in (.20, .62, 1.04, 1.48):
            k.tube([(-.42, y, -.24), (.42, y, -.24), (.42, y, .24), (-.42, y, .24), (-.42, y, -.24)], .008, CHROME, 6)
            for i in range(9):
                rod(k, (-.36 + i * .09, y, -.24), (-.36 + i * .09, y, .24), .0035, CHROME, 4, fine=1)
        for r, y in enumerate((.21, .63, 1.05)):
            for c in range(3):
                x = -.27 + c * .27
                many = (6, 8, 5, 9, 4, 7, 7, 5, 8)[r * 3 + c]
                m = (WHITE, CELL, FABRIC.of("5a8090"), FABRIC.of("dfe6d8"))[(r + c * 2) % 4]
                if k.lod == 2:
                    k.box((.23, many * .036, .36), (x, y + many * .018, 0), m, bevel=0)
                    continue
                for i in range(many):
                    k.box((.235 - k.r.uniform(0, .012), .034, .38 - k.r.uniform(0, .02)), (x + k.r.uniform(-.004, .004), y + .018 + i * .036, 0), m if i % 4 else m.shade(.93), bevel=.010 if k.lod == 0 else 0)
    else:
        for x in (-.26, .26):
            for z in (-.24, .24):
                rod(k, (x, .13, z), (x, .92, z), .013, CHROME, 8)
                caster(k, (x, 0, z), .055, False)
        for y in (.16, .92):
            k.tube([(-.26, y, -.24), (.26, y, -.24), (.26, y, .24), (-.26, y, .24), (-.26, y, -.24)], .013, CHROME, 8)
        bag = FABRIC.of("5a7f9a")
        k.loft([[(sx * (.235 + b), y, sz * (.215 + b)) for sx, sz in ((-1, -1), (0, -1.06), (1, -1), (1.05, 0), (1, 1), (0, 1.06), (-1, 1), (-1.05, 0))] for y, b in ((.19, -.05), (.26, .015), (.45, .035), (.70, .010), (.90, .012), (.93, .030))], bag, angle=70)
        for i in range(5):
            k.push((k.r.uniform(-.09, .09), .93 + i * .022, k.r.uniform(-.08, .08)), (0, i * 70, 0))
            k.sheet(.34, .30, lambda u, v: .045 * (1 - u * u) * (1 - v * v) + .012 * math.sin(u * 7 + i) * math.cos(v * 6), (0, 0, 0), (WHITE, CELL, FABRIC.of("dfe6d8"))[i % 3], nx=10, nz=9, thick=.004)
            k.pop()
        k.box((.26, .12, .003), (0, .62, .262), PAPER, bevel=0)
        k.text("SOILED LINEN", .026, (0, .62, .2645), PLASTIC.of("b8281c"), font=HEAVY, depth=0, fine=1)


@f_("walkers", 1)
def walkers(k, n):
    """Three frames to walk with, folded into each other, and a pair of crutches against the wall."""
    for i in range(3):
        k.push((-.12, 0, .02 + i * .10))
        for s in (-1, 1):
            k.tube([(s * .27, .03, -.10), (s * .25, .80, -.03), (s * .25, .85, .02), (s * .25, .80, .07), (s * .28, .03, .14)], .012, CHROME, 8)
            k.tube([(s * .25, .845, -.01), (s * .25, .85, .02), (s * .25, .845, .05)], .018, RUBBER, 8, fine=0)
            for z in (-.10, .14):
                k.cyl(.018, .035, (s * .272, .018, z), RUBBER, sides=10)
        k.tube([(-.25, .60, -.05), (-.10, .66, -.05), (.10, .66, -.05), (.25, .60, -.05)], .011, CHROME, 8)
        rod(k, (-.26, .36, -.07), (.26, .36, -.07), .010, CHROME, 6)
        k.pop()
    k.push((.36, 0, -.05), (0, 0, 0))
    crutches(k, 0)
    k.pop()
