"""The rest of a home (data/interiors/pieces.json has no rows for most of it yet). Standing things: origin on the floor in the middle,
front +z. What hangs on a wall: origin at the middle of its back. What hangs from a ceiling: origin at the ceiling."""
import math

from kit import A, B, BAG, CARD, CARPET, CAST, CERAMIC, CHROME, CLOTH, CONCRETE, FABRIC, FOAM, GLASS, KNIT, LEAF, LEATHER, PAINT, PAPER, PLASTIC, RAW, ROOMWOOD, RUBBER, RUST, STEEL, STONE, TILE, WOOD, ZINC, Mat, glow
from . import model
from .rough import WHITE, lay
from .tools import BRASS, HEAVY, SANS, TAU, flat, ring, rod

BLACK = PLASTIC.of("17181a")
DARK = Mat("chrome", "101214")
SHADE = Mat("fabric", "f0e0c0", glow=.9)


def f_(name, n):
    return model("furniture", name, n)


def cloth_wall(k, w, h, folds, deep, mat, at=(0, 0, 0), gather=0.0, fine=0, sway=0.0):
    """Cloth hanging down from its top edge at `at`: folds across, gather = how far the bottom is pulled in."""
    if k.skip(fine):
        return
    nx = max(int(folds * (6, 3, 2)[k.lod]), 4)
    ny = (6, 3, 1)[k.lod]
    s = k.r.uniform(0, 6)
    v = []
    for j in range(ny + 1):
        t = j / ny
        for i in range(nx + 1):
            u = i / nx * 2 - 1
            x = u * w / 2 * (1 - gather * math.sin(t * math.pi * .5))
            v.append((x + sway * t, -h * t, deep * (.6 + .4 * t) * math.sin(u * folds * math.pi + s) + .010 * math.sin(t * 5 + u * 3)))
    f = [(j * (nx + 1) + i, (j + 1) * (nx + 1) + i, (j + 1) * (nx + 1) + i + 1, j * (nx + 1) + i + 1) for j in range(ny) for i in range(nx)]
    k.add(v, f, mat, at=at, angle=80)
    k.add([(x, y, z - .003) for x, y, z in v], [g[::-1] for g in f], mat, at=at, angle=80)


# ------------------------------------------------------------------------------------------------------------- the kitchen
@f_("stove", 3)
def stove(k, n):
    """Electric coils, gas, and one nobody cleans."""
    c = [WHITE, STEEL, WHITE.shade(.72)][n]
    k.box((.76, .82, .64), (0, .46, 0), c, bevel=.008)
    k.box((.70, .06, .58), (0, .03, -.01), DARK, bevel=.002)
    k.box((.76, .035, .66), (0, .895, 0), c if n != 1 else CAST, bevel=.006)
    k.box((.76, .17, .055), (0, .995, -.300), c, bevel=.010)
    k.box((.22, .06, .004), (0, 1.0, -.2715), glow("50e0a0", .7), bevel=0)
    k.text("7:15", .036, (0, 1.0, -.2690), DARK, font=SANS, depth=0, fine=1)
    for i in range(4):
        x = (-.31, -.20, .20, .31)[i]
        k.cyl(.023, .022, (x, 1.0, -.262), DARK, (90, 0, 0), sides=16, bevel=.003)
        k.box((.004, .018, .004), (x, 1.008, -.250), WHITE, bevel=0, fine=1)
    for i, (x, z, r) in enumerate(((-.19, .16, .10), (.19, .16, .08), (-.19, -.13, .08), (.19, -.13, .10))):
        if n == 1:
            k.cyl(.045, .016, (x, .918, z), CAST, sides=18, bevel=.003)
            for a in range(4):
                b = TAU * a / 4 + .78
                rod(k, (x + math.cos(b) * .03, .940, z + math.sin(b) * .03), (x + math.cos(b) * .135, .940, z + math.sin(b) * .135), .006, CAST, 5)
        else:
            k.lathe([(r + .018, .913), (r + .012, .917), (r + .004, .909), (0, .905)], (x, 0, z), CHROME, sides=26, fine=0)
            pts = []
            for j in range(56):
                t = j / 55
                a = t * TAU * 3.2
                pts.append((x + math.cos(a) * r * (.18 + .82 * t), .919, z + math.sin(a) * r * (.18 + .82 * t)))
            k.tube(pts, .0055, Mat("cast", "26262a") if i else glow("ff5020", 1.1) if n == 0 else Mat("cast", "26262a"), 5)
    k.box((.70, .50, .022), (0, .54, .330), c, bevel=.008)
    k.box((.46, .24, .006), (0, .53, .342), DARK, bevel=.002)
    rod(k, (-.30, .745, .375), (.30, .745, .375), .011, CHROME, 10)
    for s in (-1, 1):
        rod(k, (s * .28, .745, .340), (s * .28, .745, .375), .008, CHROME, 6)
    k.box((.70, .16, .020), (0, .17, .330), c, bevel=.006)
    if n == 2:
        for i in range(16):
            q = k.r.uniform(.008, .032)
            k.cyl(q, .0008, (k.r.uniform(-.33, .33), .9132, k.r.uniform(-.24, .28)), Mat("chrome", k.r.choice(["5a2a10", "3a2010", "8a5a1c"])), sides=12, bevel=0, fine=0 if i % 3 == 0 else 2)
        for i in range(6):
            k.box((k.r.uniform(.006, .014), k.r.uniform(.05, .22), .001), (k.r.uniform(-.32, .32), .66, .3415), Mat("chrome", "4a2a10"), bevel=0, fine=2)


@f_("microwave", 2)
def microwave(k, n):
    c = BLACK if n == 0 else WHITE.shade(.8)
    k.box((.50, .28, .36), (0, .155, 0), c, bevel=.008)
    for s in (-1, 1):
        for z in (-.13, .13):
            k.cyl(.014, .02, (s * .20, .010, z), RUBBER, sides=8, fine=2)
    k.box((.355, .25, .018), (-.065, .155, .186), c.shade(1.4 if n == 0 else 1), bevel=.005)
    k.box((.25, .16, .003), (-.080, .155, .1955), DARK, bevel=0)
    rod(k, (.088, .06, .212), (.088, .25, .212), .008, CHROME, 8)
    k.box((.105, .030, .003), (.182, .255, .1815), glow("40e0a0", .7), bevel=0)
    k.text("0:42", .022, (.182, .255, .1835), DARK, font=SANS, depth=0, fine=1)
    for i in range(12):
        k.box((.026, .018, .004), (.150 + i % 3 * .032, .215 - i // 3 * .025, .1815), WHITE.shade(.7 if n == 0 else .5), bevel=.001, fine=1)
    k.box((.094, .028, .006), (.182, .065, .1815), CHROME, bevel=.002)
    if n == 1:
        for i in range(12):
            k.ball(k.r.uniform(.004, .010), (k.r.uniform(-.2, .05), k.r.uniform(.09, .23), .1965), Mat("ceramic", "a83a1c"), 6, squash=(1, 1.4, .15), fine=0 if i % 2 else 2)


@f_("dishwasher", 1)
def dishwasher(k, n):
    k.box((.60, .74, .56), (0, .47, 0), STEEL, bevel=.006)
    k.box((.58, .10, .50), (0, .05, -.01), DARK, bevel=0)
    k.box((.60, .10, .02), (0, .78, .285), DARK, bevel=.004)
    for i in range(5):
        k.box((.030, .014, .004), (-.14 + i * .05, .78, .297), CHROME, bevel=.002, fine=2)
    k.cyl(.004, .002, (.20, .78, .2965), glow("50ff80", 1.4), (90, 0, 0), sides=8, bevel=0)
    rod(k, (-.24, .68, .315), (.24, .68, .315), .010, CHROME, 10)


@f_("trash_can_home", 3)
def trash_can_home(k, n):
    """Pedal, bathroom, one that is over full."""
    if n == 1:
        k.lathe([(0, 0), (.095, 0), (.115, .26), (.118, .262), (.112, .262), (.092, .008), (0, .008)], (0, 0, 0), WHITE, sides=24)
        for i in range(9):
            a = k.r.uniform(0, TAU)
            k.ball(k.r.uniform(.025, .036), (math.cos(a) * .055, .17 + i * .009, math.sin(a) * .055), PAPER, 6, squash=(1, .8, 1), fine=0 if i > 4 else 2)
        return
    c = STEEL if n == 0 else PLASTIC.of("d8d4c8")
    k.lathe([(.145, 0), (.15, .01), (.15, .58), (.145, .60)], (0, 0, 0), c, sides=28)
    k.lathe([(.152, 0), (.156, .02), (.150, .03)], (0, 0, 0), BLACK, sides=28)
    if n == 0:
        k.lathe([(.153, .60), (.155, .62), (.12, .665), (0, .68)], (0, 0, 0), STEEL, sides=28)
        k.box((.09, .012, .07), (0, .022, .175), BLACK, bevel=.004)
    else:
        k.lathe([(.153, .58), (.160, .60), (.158, .64), (.12, .70), (.05, .71)], (0, 0, 0), BAG.of("e8e8e4"), sides=20)
        for i in range(9):
            a = TAU * i / 9
            k.push((math.cos(a) * .07, .66 + i % 3 * .035, math.sin(a) * .07), (k.r.uniform(-40, 40), k.r.uniform(0, 180), k.r.uniform(-40, 40)))
            if i % 3 == 0:
                k.box((.10, .10, .06), (0, 0, 0), CARD, bevel=.003)
            elif i % 3 == 1:
                k.cyl(.033, .12, (0, 0, 0), PAINT.of(["b82a20", "2a5aa8", "3a8a4a"][i // 3]), sides=14)
            else:
                k.ball(.05, (0, 0, 0), PAPER, 6, squash=(1, .7, 1))
            k.pop()


# ------------------------------------------------------------------------------------------------------------------ lights
@f_("lamp_table", 4)
def lamp_table(k, n):
    """Ceramic, a banker's, lava, a bare bulb on a bottle."""
    if n == 0:
        k.lathe([(0, 0), (.065, 0), (.068, .012), (.045, .025), (.090, .10), (.085, .17), (.030, .245), (.020, .27)], (0, 0, 0), Mat("ceramic", "2a6a7a"), sides=26)
        rod(k, (0, .26, 0), (0, .34, 0), .006, BRASS, 8)
        k.lathe([(.165, .30), (.105, .52)], (0, 0, 0), SHADE, sides=28)
        k.lathe([(.104, .52), (.164, .30)], (0, 0, 0), SHADE.shade(1.2), sides=28)
        for y, r in ((.30, .166), (.52, .106)):
            k.tube([(math.cos(a) * r, y, math.sin(a) * r) for a in [TAU * i / 26 for i in range(26)]], .0035, FABRIC.of("c8a878"), 5, close=True, fine=2)
    elif n == 1:
        k.lathe([(0, 0), (.085, 0), (.088, .008), (.080, .020), (.030, .030), (.012, .05), (.010, .30)], (0, 0, 0), BRASS, sides=26)
        k.tube([(0, .29, 0), (0, .35, .02), (0, .37, .06)], .008, BRASS, 8)
        k.push((0, .355, .06), (0, 0, 90))
        k.lathe([(.075, -.14), (.080, -.13), (.080, .13), (.075, .14)], (0, 0, 0), Mat("ceramic", "1e6a42", glow=.35), (0, 90, 0), sides=20, arc=190)
        k.pop()
        rod(k, (-.10, .345, .06), (.10, .345, .06), .012, glow("fff0d0", 2.2), 8)
        k.tube([(.05, .34, .08), (.05, .27, .08)], .0014, BRASS, 4, fine=2)
        k.ball(.005, (.05, .265, .08), BRASS, 6, fine=2)
    elif n == 2:
        m = Mat("chrome", "b8bac0")
        k.lathe([(0, 0), (.055, 0), (.030, .075), (.045, .115)], (0, 0, 0), m, sides=24)
        k.lathe([(.045, .115), (.050, .14), (.034, .31), (.028, .32)], (0, 0, 0), Mat("chrome", "a838a0", glass=True, glow=.6), sides=22)
        for y, r, s in ((.15, .026, .8), (.205, .017, 1.3), (.25, .020, 1), (.29, .012, .9)):
            k.ball(r, (k.r.uniform(-.008, .008), y, k.r.uniform(-.006, .006)), glow("ff7a30", 1.4), 12, squash=(1, s, 1))
        k.lathe([(.030, .32), (.018, .37), (0, .375)], (0, 0, 0), m, sides=22)
    else:
        k.lathe([(0, 0), (.042, 0), (.045, .01), (.045, .16), (.016, .23), (.015, .28)], (0, 0, 0), Mat("chrome", "2a4a2a"), sides=20)
        k.cyl(.018, .04, (0, .295, 0), BLACK, sides=12)
        k.lathe([(.013, .312), (.016, .33), (.032, .365), (.030, .395), (0, .415)], (0, 0, 0), glow("ffd8a0", 3.0), sides=16)
        k.tube([(.018, .29, 0), (.06, .20, .02), (.055, .02, .05), (.12, .004, .10)], .003, BLACK, 5)


@f_("ceiling_light", 6)
def ceiling_light(k, n):
    """Dome, fan, bare bulb, pendant, tubes, chandelier. Hangs from y 0."""
    warm = glow("ffe4b8", 2.6)
    if n == 0:
        k.lathe([(.165, 0), (.17, -.02), (.16, -.03)], (0, 0, 0), BRASS, sides=30)
        k.lathe([(0, -.115), (.08, -.10), (.13, -.065), (.155, -.025)], (0, 0, 0), warm, sides=28)
        k.ball(.010, (0, -.120, 0), BRASS, 10, fine=2)
        for i in range(4):
            k.box((.014, .003, .008), (k.r.uniform(-.06, .06), -.107, k.r.uniform(-.06, .06)), DARK, bevel=0, fine=1)       # flies
    elif n == 1:
        k.lathe([(0, 0), (.06, 0), (.05, -.05), (.014, -.06), (.014, -.17), (.09, -.18), (.11, -.22), (.10, -.28), (.05, -.30)], (0, 0, 0), BRASS, sides=24)
        for i in range(5):
            a = TAU * i / 5
            k.push((0, -.235, 0), (0, math.degrees(a), 0))
            k.box((.10, .006, .030), (.13, 0, 0), BRASS, bevel=.002)
            k.box((.50, .008, .125), (.42, 0, 0), WOOD.of("6a4022"), (10, 0, 0), bevel=.003)
            k.pop()
        k.lathe([(0, -.40), (.05, -.385), (.075, -.34), (.055, -.30)], (0, 0, 0), warm, sides=20)
        k.tube([(.06, -.29, 0), (.065, -.50, 0)], .0012, BRASS, 4, fine=2)
    elif n == 2:
        k.cyl(.045, .02, (0, -.010, 0), WHITE, sides=18)
        rod(k, (0, 0, 0), (0, -.55, 0), .0035, BLACK, 6)
        k.cyl(.018, .05, (0, -.57, 0), BLACK, sides=14)
        k.lathe([(0, -.70), (.022, -.69), (.032, -.665), (.018, -.61), (.013, -.595)], (0, 0, 0), glow("ffe0a8", 4.0), sides=16)
    elif n == 3:
        k.cyl(.05, .025, (0, -.0125, 0), BLACK, sides=18)
        rod(k, (0, 0, 0), (0, -.60, 0), .0035, BLACK, 6)
        k.lathe([(.195, -.82), (.185, -.76), (.10, -.65), (.035, -.60), (.02, -.58), (0, -.58)], (0, 0, 0), Mat("paint", "1f4a4a"), sides=30)
        k.lathe([(.034, -.605), (.098, -.655), (.183, -.762), (.193, -.82)], (0, 0, 0), WHITE, sides=30)
        k.ball(.036, (0, -.73, 0), warm, 14)
    elif n == 4:
        k.box((1.22, .06, .16), (0, -.03, 0), WHITE, bevel=.006)
        for s in (-1, 1):
            rod(k, (-.58, -.080, s * .045), (.58, -.080, s * .045), .013, glow("eaf4ff", 3.2 if s > 0 else 1.2), 10)
            for x in (-.595, .595):
                k.box((.02, .05, .035), (x, -.078, s * .045), WHITE, bevel=.003)
    else:
        k.lathe([(0, 0), (.06, 0), (.045, -.04), (.01, -.05)], (0, 0, 0), BRASS, sides=20)
        for i in range(9):
            k.push((0, -.07 - i * .034, 0), (0, 90 * (i % 2), 0))
            k.tube([(math.cos(a) * .011, math.sin(a) * .021, 0) for a in [TAU * j / 10 for j in range(10)]], .0028, BRASS, 5, close=True, fine=0 if i % 2 == 0 else 1)
            k.pop()
        k.lathe([(0, -.36), (.03, -.38), (.018, -.44), (.055, -.52), (.03, -.60), (0, -.64)], (0, 0, 0), BRASS, sides=20)
        for i in range(8):
            a = TAU * i / 8
            c, s = math.cos(a), math.sin(a)
            k.tube([(c * .04, -.54, s * .04), (c * .14, -.62, s * .14), (c * .25, -.58, s * .25), (c * .29, -.50, s * .29)], .007, BRASS, 7)
            k.lathe([(0, -.50), (.028, -.495), (.032, -.485)], (c * .29, 0, s * .29), BRASS, sides=12)
            k.cyl(.0095, .07, (c * .29, -.455, s * .29), PAPER, sides=8)
            k.lathe([(0, -.42), (.012, -.405), (.009, -.385), (0, -.36)], (c * .29, 0, s * .29), glow("ffd8a0", 4.0), sides=8)
            for q in range(3):
                k.lathe([(0, -.012), (.0065, 0), (0, .016)], (c * (.29 - q * .07), -.555 - .02 * q - .02, s * (.29 - q * .07)), Mat("chrome", "e8f4ff"), sides=6, angle=10, fine=0 if q == 0 else 2)


# --------------------------------------------------------------------------------------------------- floors, windows, warmth
@f_("rug", 6)
def rug(k, n):
    """Persian, striped, round, shag, a bath mat, a doormat."""
    if n < 3:
        name, w, d = [("rug_persian", 2.0, 1.3), ("rug_stripe", 1.8, 1.2), ("rug_round", 1.5, 1.5)][n]
        if n == 2:
            k.cyl(.75, .010, (0, .005, 0), CARPET.of("8a5a4a"), sides=36, bevel=.003)
            o = ring(.745, 36)
            k.add([(x, .0106, z) for x, z in o], [tuple(range(len(o)))[::-1]], Mat("paper", (1, 1, 1), wear=0), [[(x / 1.5 + .5, .5 - z / 1.5) for x, z in o][::-1]], prints=[name])
        else:
            k.box((w, .010, d), (0, .005, 0), CARPET.of("6a3a2a"), bevel=.003)
            k.pane(w * .99, d * .985, (0, .0106, 0), name, (-90, 0, 0), gloss=0)
            for s in (-1, 1):
                for i in range(40):
                    z = -d / 2 + d * (i + .5) / 40
                    k.box((.05, .003, .010), (s * (w / 2 + .024), .003, z), FABRIC.of("d8c8a8"), (0, k.r.uniform(-12, 12), 0), bevel=0, fine=0 if i % 2 == 0 else 1)
    elif n == 3:
        c = CARPET.of("e0d4bc")
        k.sheet(1.7, 1.15, lambda u, v: .024 + .010 * math.sin(u * 31 + v * 7) * math.cos(v * 27 - u * 5) - .022 * max(abs(u), abs(v)) ** 14, (0, 0, 0), c, nx=30, nz=22)
        for i in range(160):
            x, z = k.r.uniform(-.83, .83), k.r.uniform(-.55, .55)
            rod(k, (x, .018, z), (x + k.r.uniform(-.03, .03), .046, z + k.r.uniform(-.03, .03)), .0045, c.shade(k.r.uniform(.8, 1.1)), 4, .001, fine=1 if i % 2 else 2)
    elif n == 4:
        k.soft((.80, .030, .50), (0, .015, 0), CARPET.of("7aa8b0"), puff=.2, round_=.15, rough=.004, n=14)
    else:
        k.box((.75, .018, .45), (0, .009, 0), Mat("carpet", "8a6a3a"), bevel=.003)
        k.box((.68, .001, .38), (0, .0186, 0), Mat("carpet", "9a7a44"), bevel=0, fine=2)
        k.text("WIPE", .10, (0, .0195, -.06), BLACK, (-90, 0, 0), font=HEAVY, depth=0, fine=2)
        k.text("YOUR FEET", .065, (0, .0195, .06), BLACK, (-90, 0, 0), font=HEAVY, depth=0, fine=2)


def _woven(k, name, w, d, tuft):
    """A rug that lies flat, its print on top, threads at both ends."""
    k.box((w, .009, d), (0, .0045, 0), CARPET.of("4a3a30"), bevel=.003)
    k.pane(w * .995, d * .995, (0, .0096, 0), name, (-90, 0, 0), gloss=0)
    n = int(d / .034)
    for s in (-1, 1):
        k.box((.045, .003, d), (s * (w / 2 + .020), .002, 0), FABRIC.of("cdbb98"), bevel=0, fine=2)
        for i in range(n):
            z = -d / 2 + d * (i + .5) / n
            k.box((tuft, .004, .012), (s * (w / 2 + tuft / 2), .003, z), FABRIC.of("d8c8a8"), (0, k.r.uniform(-14, 14), 0), bevel=0, fine=1)


@f_("area_rug", 5)
def area_rug(k, n):
    """What lies in front of a sofa (tools/textures/rugs.py)."""
    _woven(k, "weave_%d" % n, 2.72, 1.79, .06)


@f_("hall_rug", 2)
def hall_rug(k, n):
    """For halls and along counters."""
    _woven(k, "runner_%d" % n, 2.55, .80, .05)


@f_("curtain", 5)
def curtain(k, n):
    """Open, shut, sheer, a blanket nailed up, a shower's. 1.6 m wide, hung from y 0 down; its back at z 0."""
    if n == 3:
        cloth_wall(k, 1.6, 1.45, 2, .020, FABRIC.of("6a3a3a"), (0, 0, .03), .02)
        for x in (-.76, -.3, .22, .74):
            k.cyl(.006, .004, (x, -.02, .056), STEEL, (90, 0, 0), sides=8, fine=2)
        return
    rod(k, (-.86, .02, .075), (.86, .02, .075), .012, BRASS if n < 2 else CHROME, 10)
    for s in (-1, 1):
        k.ball(.022, (s * .87, .02, .075), BRASS if n < 2 else CHROME, 12)
        rod(k, (s * .80, .02, 0), (s * .80, .02, .075), .007, BRASS if n < 2 else CHROME, 6)
    m = [CLOTH, CLOTH, Mat("fabric", "f4f4f0", glow=.05), None, Mat("bag", "e8eef0")][n]
    h = 1.62 if n < 3 else 1.85
    if n == 0:
        for s in (-1, 1):
            cloth_wall(k, .42, h, 5, .030, m, (s * .60, 0, .075), .10)
            k.tube([(s * .60 + math.cos(a) * .19, -h * .55 - .02 * math.cos(a), .075 + math.sin(a) * .045) for a in [TAU * i / 14 for i in range(14)]], .010, BRASS, 5, close=True, fine=2)
    elif n in (1, 2):
        for s in (-1, 1):
            cloth_wall(k, .80, h, 8 if n == 1 else 10, .026, m, (s * .40, 0, .075))
    else:
        cloth_wall(k, 1.60, h, 12, .028, m, (0, 0, .075))
        for i in range(12):
            k.tube([(-.75 + i * .136, .005 + math.cos(a) * .020, .075 + math.sin(a) * .020) for a in [TAU * j / 10 for j in range(10)]], .0028, CHROME, 4, close=True, fine=1)
        for i in range(7):
            k.cyl(.05, .001, (-.65 + i * .22, -.3 - (i * 37 % 11) * .12, .108), PAINT.of(["3a8ab0", "e8a040"][i % 2]), (90, 0, 0), sides=14, bevel=0, fine=2)


@f_("blinds", 3)
def blinds(k, n):
    """Open, shut, and with the slats somebody looked through."""
    w, h = 1.2, 1.4
    k.box((w + .03, .045, .05), (0, -.0225, .03), WHITE, bevel=.004)
    many = 44
    for i in range(many):
        y = -.06 - i * (h - .08) / many
        t = 18 if n == 0 else 72
        if n == 2 and 14 < i < 20:
            for s in (-1, 1):
                bend = (i - 17) * 7
                k.box((w * .52, .0014, .026), (s * w * .24, y + (17 - i) * .006 * (1 if i < 17 else 1), .03), PLASTIC.of("e0dcd0"), (60, 0, s * bend), bevel=0, fine=0 if i % 2 else 1)
            continue
        k.box((w, .0014, .026), (0, y, .03), PLASTIC.of("e0dcd0"), (t, 0, 0), bevel=0, fine=0 if i % 4 == 0 else 1)
    if k.lod:
        k.box((w, h - .10, .004), (0, -.05 - (h - .08) / 2, .028), PLASTIC.of("d0ccc0"), bevel=0) if n else None
    for x in (-.42, 0, .42):
        rod(k, (x, -.05, .046), (x, -h, .046), .0012, WHITE, 3, fine=1)
    k.box((w, .020, .030), (0, -h, .03), WHITE, bevel=.004)
    rod(k, (-.55, -.05, .06), (-.55, -.85, .062), .004, GLASS, 6, fine=2)
    rod(k, (.55, -.05, .06), (.55, -.95, .062), .0015, WHITE, 4, fine=2)


@f_("fireplace", 3)
def fireplace(k, n):
    """Brick with a mantel, a wood stove, a gas one that glows. Back at z -0.25."""
    r = k.r
    if n == 1:
        for x in (-.24, .24):
            for z in (-.16, .16):
                k.tube([(x, .20, z), (x * 1.15, .0, z * 1.15)], [.022, .014], CAST, 8)
        k.box((.62, .50, .46), (0, .45, 0), CAST, bevel=.018)
        k.box((.70, .035, .52), (0, .72, 0), CAST, bevel=.010)
        k.box((.40, .32, .02), (0, .47, .238), CAST.shade(1.3), bevel=.010)
        k.box((.28, .19, .006), (0, .49, .250), glow("ff7a20", 1.4), bevel=.003)
        for i in range(3):
            k.box((.012, .20, .010), (-.07 + i * .07, .49, .256), CAST, bevel=.002, fine=2)
        k.tube([(.17, .52, .25), (.20, .47, .28), (.20, .40, .28)], .008, CHROME, 6)
        k.cyl(.075, 1.7, (0, 1.58, -.08), CAST, sides=18)
        for y in (.76, 1.5, 2.2):
            k.lathe([(.077, y), (.084, y + .01), (.084, y + .03), (.077, y + .04)], (0, 0, -.08), CAST, sides=18, fine=2)
        k.lathe([(0, .74), (.065, .74), (.075, .78), (.070, .84), (.040, .86), (0, .87)], (.18, 0, .10), Mat("ceramic", "2a5a8a"), sides=18)
        return
    m = Mat("concrete", "9a4a36") if n == 0 else STONE
    w, h = 1.5, 1.15
    k.box((w + .2, .06, .62), (0, .03, .06), m.shade(.8), bevel=.006)
    for s in (-1, 1):
        k.box((.36, h - .06, .40), (s * .57, .06 + (h - .06) / 2, -.05), m.shade(.55) if n == 0 else m, bevel=.004)
    k.box((w - .72, h - .80, .40), (0, .80 + (h - .80) / 2, -.05), m.shade(.55) if n == 0 else m, bevel=.004)
    k.box((.80, .76, .04), (0, .43, -.23), DARK, bevel=0)
    if n == 0:
        for j in range(15):
            y = .10 + j * .0725
            for i in range(8):
                x = -w / 2 + .095 + i * .194 + (.097 if j % 2 else 0)
                if x + .09 > w / 2 + .02 or (abs(x) < .45 and y < .78):
                    continue
                k.box((.184, .062, .02), (x, y, .152), m.shade(r.uniform(.75, 1.15)), bevel=.004, fine=1 if j % 2 else 0) if k.lod < 2 else None
        k.box((w + .22, .07, .50), (0, h + .035, -.02), WOOD.of("5a3a22"), bevel=.010)
    else:
        k.box((w + .16, .06, .48), (0, h + .03, -.02), STONE, bevel=.010)
        k.box((.76, .70, .01), (0, .43, .12), GLASS, bevel=0)
    for i in range(4):
        k.push((-.15 + i * .10, .13 + (i % 2) * .09, -.06 + (i % 2) * .05), (0, 90 + r.uniform(-25, 25) - 90, r.uniform(-8, 8)))
        rod(k, (-.24, 0, 0), (.24, 0, 0), .045, Mat("rawwood", "4a3a2a"), 9)
        k.pop()
    for i in range(9):
        x, q = r.uniform(-.24, .24), r.uniform(.12, .30)
        k.lathe([(0, 0), (.04, q * .25), (.026, q * .6), (0, q)], (x, .16, -.05 + r.uniform(-.06, .08)), glow(["ff8a20", "ffb040", "ff5a10"][i % 3], 2.6), sides=6, squash=(1, .5))
    for s in (-1, 1):
        k.tube([(s * .20, .06, .16), (s * .20, .20, .16), (s * .20, .26, .15)], [.012, .010, .018], CAST, 8, fine=2)


@f_("radiator", 3)
def radiator(k, n):
    """Iron, baseboard, a little heater that glows."""
    if n == 0:
        for i in range(10):
            x = (i - 4.5) * .072
            k.box((.058, .56, .15), (x, .36, 0), PAINT.of("d8d4c6"), bevel=.018)
            for z in (-.04, .04):
                k.box((.060, .42, .018), (x, .36, z), PAINT.of("a8a498"), bevel=.004, fine=2)
        for s in (-1, 1):
            k.box((.04, .09, .14), (s * .30, .045, 0), PAINT.of("d8d4c6"), bevel=.008)
        k.tube([(.36, .13, 0), (.44, .13, 0), (.44, 0, 0)], .014, BRASS, 8)
        k.cyl(.026, .03, (.44, .20, 0), WOOD.of("3a2a1c"), sides=12)
    elif n == 1:
        k.box((1.5, .19, .012), (0, .12, -.03), WHITE, bevel=.002)
        k.box((1.5, .12, .012), (0, .13, .035), WHITE, (6, 0, 0), bevel=.002)
        k.box((1.5, .012, .06), (0, .21, .0), WHITE, (-14, 0, 0), bevel=.002)
        for i in range(48):
            k.box((.002, .055, .05), (-.72 + i * .0306, .075, .005), STEEL, bevel=0, fine=1)
        for s in (-1, 1):
            k.box((.03, .215, .075), (s * .75, .1125, 0), WHITE, bevel=.004)
    else:
        k.box((.34, .42, .10), (0, .25, 0), CHROME, bevel=.02)
        k.box((.29, .32, .012), (0, .26, .046), DARK, bevel=0)
        for i in range(3):
            rod(k, (-.13, .17 + i * .09, .056), (.13, .17 + i * .09, .056), .009, glow("ff6a20", 2.4), 8)
        for i in range(11):
            rod(k, (-.13 + i * .026, .10, .066), (-.13 + i * .026, .42, .066), .0016, CHROME, 4, fine=1)
        for s in (-1, 1):
            k.box((.05, .03, .20), (s * .14, .015, 0), BLACK, bevel=.006)
        k.tube([(.12, .06, -.05), (.22, .006, -.12), (.35, .006, -.04)], .004, BLACK, 5)


# -------------------------------------------------------------------------------------------------------------- the basement
@f_("water_heater", 1)
def water_heater(k, n):
    k.lathe([(0, .05), (.235, .05), (.245, .06), (.245, 1.42), (.235, 1.45), (0, 1.47)], (0, 0, 0), PAINT.of("d8d8d0"), sides=30)
    for i in range(3):
        a = TAU * i / 3
        k.cyl(.02, .06, (math.cos(a) * .17, .03, math.sin(a) * .17), CAST, sides=8)
    for x in (-.10, .10):
        rod(k, (x, 1.46, 0), (x, 2.2, 0), .013, Mat("chrome", "b8683a"), 10)
    k.box((.13, .15, .07), (0, .26, .26), CAST, bevel=.008)
    k.cyl(.022, .02, (0, .28, .30), PAINT.of("b82a20"), (90, 0, 0), sides=14)
    k.cyl(.018, .06, (.12, .12, .25), BRASS, (90, 0, 0), sides=10)
    k.box((.16, .22, .002), (0, .85, .2455), PAINT.of("e8c01c"), bevel=0)
    k.text("HOT", .05, (0, .90, .2470), BLACK, font=HEAVY, depth=0, fine=2)
    k.text("40 GAL", .026, (0, .82, .2470), BLACK, font=HEAVY, depth=0, fine=1)
    k.tube([(.245, 1.30, .05), (.275, 1.28, .06), (.275, .15, .06)], .010, Mat("chrome", "b8683a"), 8)


@f_("breaker_box", 2)
def breaker_box(k, n):
    """Hangs: middle of its back at the origin."""
    g = PAINT.of("8a9090")
    k.box((.36, .62, .09), (0, 0, .045), g, bevel=.004)
    for x in (-.08, .06):
        rod(k, (x, .30, .045), (x, .75, .045), .014, ZINC, 8)
    if n == 0:
        k.box((.33, .56, .008), (0, 0, .094), g.shade(1.1), bevel=.003)
        k.box((.03, .05, .010), (.13, 0, .100), CHROME, bevel=.003)
        k.box((.10, .05, .001), (0, .20, .0985), PAINT.of("e8c01c"), bevel=0, fine=2)
        k.text("DANGER", .018, (0, .20, .0995), BLACK, font=HEAVY, depth=0, fine=1)
        return
    k.box((.32, .57, .003), (0, 0, .090), DARK, bevel=0)
    k.push((-.175, 0, .092), (0, -112, 0))
    k.box((.33, .56, .008), (.165, 0, 0), g.shade(1.1), bevel=.003)
    k.box((.22, .36, .001), (.165, .02, .005), PAPER, bevel=0, fine=2)
    k.pop()
    for i in range(12):
        for s in (-1, 1):
            k.box((.075, .028, .018), (s * .045, .20 - i * .036, .100), BLACK.shade(1.6), bevel=.002, fine=0 if i % 2 == 0 else 1)
            k.box((.016, .010, .010), (s * (.030 if (i, s) != (4, 1) else .055), .20 - i * .036, .113), WHITE if (i, s) != (4, 1) else PAINT.of("d83a20"), bevel=.001, fine=1)
    k.text("DRYER", .012, (.115, .057, .0925), WHITE, font=SANS, depth=0, fine=1)


@f_("laundry_basket", 2)
def laundry_basket(k, n):
    c = PLASTIC.of("e8e8e4" if n == 0 else "7aa8c8")
    for y, r in ((.0, .19), (.10, .205), (.20, .22), (.30, .235)):
        k.tube([(math.cos(a) * r * 1.25, y + .008, math.sin(a) * r * .9) for a in [TAU * i / 26 for i in range(26)]], .008 if y < .3 else .013, c, 6, close=True)
    for i in range(30):
        a = TAU * i / 30
        rod(k, (math.cos(a) * .19 * 1.25, .008, math.sin(a) * .19 * .9), (math.cos(a) * .235 * 1.25, .305, math.sin(a) * .235 * .9), .006, c, 4, fine=0 if i % 2 == 0 else 1)
    k.cut([(math.cos(a) * .19 * 1.25, math.sin(a) * .19 * .9) for a in [TAU * i / 22 for i in range(22)]], .006, (0, .004, 0), c, (-90, 0, 0))
    if n == 1:
        for i, q in enumerate(("c83a3a", "e8e4dc", "3a5a8a", "8a8a80", "e8c060", "2a2a30")):
            a = i * 1.1
            lay(k, .36, .30, .13, KNIT.of(q) if i % 2 else FABRIC.of(q), (math.cos(a) * .06, .21 + i * .022, math.sin(a) * .05), i * 50, 1.0, 9, 8, fine=0 if i > 1 else 2)


@f_("ironing_board", 1)
def ironing_board(k, n):
    o = [(-.62, -.17), (.30, -.17), (.55, -.10), (.68, 0), (.55, .10), (.30, .17), (-.62, .17)]
    flat(k, o, .030, .86, FABRIC.of("6a9ab0"), .010)
    for s in (-1, 1):
        k.tube([(s * .45, .86, -.04 * s), (-s * .42, .02, -.04 * s)], .012, STEEL, 8)
        rod(k, (-s * .42, .015, -.20), (-s * .42, .015, .20), .012, STEEL, 8)
    k.push((-.34, .893, 0), (0, 0, 0))                 # the iron on its heel
    k.loft([[(-.10, y, -w), (.02, y, -w), (.09, y, -w * .5), (.12, y, 0), (.09, y, w * .5), (.02, y, w), (-.10, y, w)] for y, w in ((0, .055), (.012, .055), (.045, .036))], CHROME)
    k.tube([(-.08, .04, 0), (-.085, .10, 0), (.02, .115, 0), (.07, .05, 0)], .015, PLASTIC.of("2a5a8a"), 8)
    k.pop()
    k.tube([(-.42, .97, 0), (-.60, .92, .05), (-.66, .40, .12), (-.70, .01, .20)], .004, BLACK, 5)


@f_("vacuum", 2)
def vacuum(k, n):
    if n == 0:
        k.soft((.32, .10, .30), (0, .05, .12), PLASTIC.of("a82a2a"), puff=.2, round_=.3, n=7)
        k.push((0, .10, .02), (-16, 0, 0))
        k.lathe([(0, 0), (.07, .0), (.095, .06), (.095, .40), (.06, .50), (.02, .52)], (0, 0, 0), PLASTIC.of("2a2c30"), sides=20)
        k.lathe([(.097, .12), (.097, .34)], (0, 0, 0), Mat("chrome", "8ac0d0", glass=True), sides=20)
        rod(k, (0, .50, 0), (0, .98, 0), .014, CHROME, 8)
        k.tube([(0, .96, 0), (0, 1.05, -.03), (0, 1.12, .02), (0, 1.05, .07), (0, .97, .03)], .014, BLACK, 8)
        k.pop()
        k.tube([(.08, .18, .02), (.17, .30, -.10), (.13, .60, -.18), (.03, .62, -.17)], .018, BLACK, 8)
    else:
        k.cyl(.17, .28, (0, .22, 0), PLASTIC.of("2a5a8a"), sides=26, bevel=.02)
        k.lathe([(.172, .36), (.17, .42), (.10, .47), (0, .48)], (0, 0, 0), PLASTIC.of("1a1b1d"), sides=26)
        for i in range(4):
            a = TAU * (i + .5) / 4
            k.ball(.035, (math.cos(a) * .16, .035, math.sin(a) * .16), BLACK, 10)
        k.tube([(0, .30, .17), (.02, .36, .32), (.18, .50, .45), (.36, .62, .30), (.38, .60, .10)], .022, BLACK, 10)
        rod(k, (.38, .62, .12), (.42, .06, .62), .014, CHROME, 8)
        k.box((.28, .035, .08), (.42, .025, .65), BLACK, bevel=.008)
        k.text("GULP", .06, (0, .24, .172), WHITE, font=HEAVY, depth=0, fine=2)


# ---------------------------------------------------------------------------------------------------------------- the walls
@f_("picture_frame", 6)
def picture_frame(k, n):
    """Landscape, orca, a map, a diploma, a photo, an abstract hung crooked. Middle of the back at the origin."""
    name, w, h = [("paint_land", .70, .50), ("paint_orca", .60, .44), ("map", .80, .60), ("diploma", .36, .28), ("photo", .20, .26), ("paint_abstract", .55, .55)][n]
    m = [Mat("chrome", "b08a40"), WOOD.of("3a2214"), WOOD.of("8a5a30"), BLACK, WOOD.of("c8a070"), WHITE][n]
    t = .045 if n in (0, 1) else .024
    if n == 5:
        k.push((0, 0, 0), (0, 0, -5))
    for s in (-1, 1):
        k.box((w + t * 2, t, .024), (0, s * (h / 2 + t / 2), .012), m, bevel=.005)
        k.box((t, h, .024), (s * (w / 2 + t / 2), 0, .012), m, bevel=.005)
    if n > 1:
        k.box((w, h, .004), (0, 0, .004), PAPER, bevel=0)
        k.pane(w - .05, h - .05, (0, 0, .0066), name)
    else:
        k.pane(w, h, (0, 0, .008), name, gloss=.5)
        for s in (-1, 1):
            k.box((w + .01, .006, .028), (0, s * (h / 2 + .006), .014), m.shade(1.2), bevel=.001, fine=2)
    if n == 5:
        k.pop()


@f_("poster", 12)
def poster(k, n):
    """Taped or pinned up. Middle of the back at the origin."""
    w, h = .46, .69
    r = k.r
    nx, ny = (4, 6) if k.lod == 0 else (2, 2) if k.lod == 1 else (1, 1)
    curl = r.choice((-1, 1))
    v, uv = [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            u, q = i / nx * 2 - 1, j / ny * 2 - 1
            v.append((u * w / 2, q * h / 2, .003 + .035 * max(u * curl - q - 1.2, 0) ** 2 + .002 * abs(math.sin(u * 4 + q * 3))))
            uv.append((i / nx, j / ny))
    f = [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i) for j in range(ny) for i in range(nx)]
    k.add(v, f, Mat("paper", (1, 1, 1), wear=.25), [[uv[i] for i in g] for g in f], prints=["poster_%d" % n] * len(f), angle=80)
    k.add([(x, y, z - .0006) for x, y, z in v], [g[::-1] for g in f], PAPER, angle=80)
    for x, y in ((-1, 1), (1, 1), (-curl, -1)):
        if n % 2:
            k.box((.05, .018, .0006), (x * w * .47, y * h * .485, .0046), Mat("plastic", "d8d0b0"), (0, 0, 45 * x * y), bevel=0, fine=2)
        else:
            k.cyl(.005, .006, (x * w * .47, y * h * .485, .006), PAINT.of(["d83a30", "e8c020", "2a5aa8"][n // 2 % 3]), (90, 0, 0), sides=10, fine=2)


@f_("clock", 5)
def clock(k, n):
    """Wall, alarm, mantel, grandfather, cuckoo. The first and the last hang; the rest stand."""
    def hands(at, r, deep=0):
        x, y, z = at
        for a, l, w in ((-128, .52, .035), (62, .78, .022)):
            k.push((x, y, z), (0, 0, a))
            k.box((r * w * 2, r * l, .0015), (0, r * l * .42, 0), BLACK, bevel=0, fine=0)
            k.pop()
        k.cyl(r * .05, .004, (x, y, z + .001), BLACK, (90, 0, 0), sides=10, bevel=0, fine=2)
    def face(at, r):
        o = ring(r, 30)
        k.add([(at[0] + x, at[1] + y, at[2]) for x, y in o], [tuple(range(len(o)))], Mat("paper", (1, 1, 1), wear=.3), [[(x / r / 2 + .5, y / r / 2 + .5) for x, y in o]], prints=["clock_face"])
    if n == 0:
        k.lathe([(0, 0), (.155, 0), (.16, .01), (.155, .035), (.140, .035), (.138, .012)], (0, 0, 0), BLACK, (90, 0, 0), 34)
        face((0, 0, .013), .139)
        hands((0, 0, .018), .139)
    elif n == 1:
        k.soft((.16, .075, .085), (0, .040, 0), BLACK, puff=.1, round_=.3, n=6)
        k.pane(.115, .042, (0, .044, .0445), "clock_red", shine=1.6)
        k.box((.06, .008, .03), (0, .080, 0), CHROME, bevel=.002, fine=2)
    elif n == 2:
        m = WOOD.of("5a3018")
        k.cut([(-.19, 0), (.19, 0), (.17, .05), (.12, .09), (.095, .19), (.05, .225), (-.05, .225), (-.095, .19), (-.12, .09), (-.17, .05)], .10, (0, .02, 0), m, bevel=.006)
        k.box((.42, .025, .13), (0, .0125, 0), m, bevel=.005)
        k.lathe([(.070, 0), (.078, .004), (.074, .012), (.066, .010)], (0, .145, .050), BRASS, (90, 0, 0), 26)
        face((0, .145, .0535), .067)
        hands((0, .145, .056), .067)
    elif n == 3:
        m = WOOD.of("4a2814")
        k.box((.50, .30, .30), (0, .15, 0), m, bevel=.010)
        k.box((.36, 1.10, .24), (0, .85, 0), m, bevel=.008)
        k.box((.48, .46, .28), (0, 1.62, 0), m, bevel=.010)
        k.cut([(-.27, 0), (.27, 0), (.24, .05), (.10, .11), (.03, .16), (-.03, .16), (-.10, .11), (-.24, .05)], .28, (0, 1.85, 0), m, bevel=.010)
        face((0, 1.62, .1415), .17)
        k.lathe([(.168, 0), (.180, .003), (.178, .012), (.166, .010)], (0, 1.62, .140), BRASS, (90, 0, 0), 30)
        hands((0, 1.62, .146), .17)
        k.box((.24, .90, .006), (0, .86, .120), DARK, bevel=0)
        rod(k, (0, 1.28, .127), (.035, .62, .127), .004, BRASS, 6)
        k.cyl(.055, .008, (.037, .60, .128), BRASS, (90, 0, 0), sides=22)
        for x in (-.06, 0, .06):
            k.cyl(.016, .20, (x, 1.02 + abs(x), .132), BRASS, sides=12, fine=2)
        k.box((.25, .92, .003), (0, .86, .143), GLASS, bevel=0)
    else:
        m = WOOD.of("6a3a1c")
        k.box((.17, .20, .10), (0, 0, .055), m, bevel=.004)
        for s in (-1, 1):
            k.push((s * .065, .115, .06), (0, 0, s * -42))
            k.box((.19, .014, .15), (0, 0, 0), m.shade(.7), bevel=.003)
            k.pop()
        k.cut([(-.085, .10), (.085, .10), (0, .172)], .09, (0, 0, .055), m)
        k.box((.036, .046, .004), (0, .115, .102), DARK, bevel=0)
        k.ball(.014, (0, .112, .120), PAINT.of("d8a020"), 10, squash=(.8, .9, 1.3))
        k.lathe([(0, 0), (.004, .0), (0, .012)], (0, .112, .137), PAINT.of("b8401c"), (90, 0, 0), 6, fine=2)
        face((0, -.015, .1065), .052)
        hands((0, -.015, .108), .052)
        for i in range(7):
            a = -.4 - i * .4
            k.push((math.cos(a) * .10, -.03 + math.sin(a) * .09, .107), (90, 0, math.degrees(a)))
            k.ball(.024, (0, 0, 0), WOOD.of("4a5a24"), 6, squash=(1.2, .25, .6), fine=2)
            k.pop()
        rod(k, (0, -.10, .06), (.03, -.34, .06), .002, BRASS, 5)
        k.cyl(.020, .005, (.031, -.35, .06), WOOD.of("4a2a14"), (90, 0, 0), sides=14)
        for x, y in ((-.04, -.48), (.05, -.60)):
            rod(k, (x, -.10, .07), (x, y, .07), .0014, BRASS, 4)
            k.lathe([(0, -.03), (.010, -.024), (.016, 0), (.010, .024), (.012, .034), (0, .04)], (x, y - .02, .07), WOOD.of("4a2a14"), sides=10)


@f_("mirror", 3)
def mirror(k, n):
    """Gilded for a wall, one that stands, one somebody hit."""
    glass = Mat("chrome", "c4d0d4", wear=0)
    if n == 1:
        m = WOOD.of("5a3a22")
        for s in (-1, 1):
            k.tube([(s * .27, .02, .20), (s * .27, .20, .02), (s * .27, 1.0, 0)], .016, m, 8)
            rod(k, (s * .27, .20, .02), (s * .27, .02, -.20), .016, m, 8)
            k.ball(.022, (s * .27, 1.02, 0), m, 10)
        k.push((0, .95, 0), (-7, 0, 0))
        k.cut(k.rounded(.50, 1.50, .10), .020, (0, 0, 0), m, bevel=.006)
        k.cut(k.rounded(.44, 1.44, .08), .002, (0, 0, .0115), glass)
        k.pop()
        return
    w, h = (.62, .82) if n == 0 else (.50, .60)
    if n == 0:
        g = Mat("chrome", "c09a48")
        o = [(math.cos(a) * w / 2, math.sin(a) * h / 2) for a in [TAU * i / 36 for i in range(36)]]
        k.tube([(x, y, .02) for x, y in o], .030, g, 8, close=True)
        k.cut([(x * .97, y * .97) for x, y in o], .003, (0, 0, .012), glass)
        for i in range(24):
            a = TAU * i / 24
            k.ball(.022, (math.cos(a) * (w / 2 + .022), math.sin(a) * (h / 2 + .022), .018), g, 6, squash=(1, 1, .6), fine=0 if i % 2 == 0 else 2)
        k.push((0, h / 2 + .06, .02))
        for i in range(5):
            a = math.radians(30 + i * 30)
            k.tube([(0, 0, 0), (math.cos(a) * .05, math.sin(a) * .06, .008), (math.cos(a) * .09, math.sin(a) * .08, 0)], [.014, .012, .004], g, 6)
        k.pop()
    else:
        k.box((w + .05, h + .05, .018), (0, 0, .009), BLACK, bevel=.004)
        k.box((w, h, .002), (0, 0, .0185), glass, bevel=0)
        c = (.06, .08)
        for i in range(13):
            a = TAU * i / 13 + k.r.uniform(-.15, .15)
            pts = [(c[0], c[1], .0200)]
            q = 0
            while q < .40:
                q += .08
                x, y = c[0] + math.cos(a) * q + k.r.uniform(-.012, .012), c[1] + math.sin(a) * q + k.r.uniform(-.012, .012)
                if abs(x) > w / 2 or abs(y) > h / 2:
                    break
                pts.append((x, y, .0200))
            if len(pts) > 1:
                k.tube(pts, .0011, DARK, 3)
        for q in (.03, .07):
            k.tube([(c[0] + math.cos(a) * q * k.r.uniform(.8, 1.2), c[1] + math.sin(a) * q * k.r.uniform(.8, 1.2), .0200) for a in [TAU * i / 13 for i in range(13)]], .0010, DARK, 3, close=True, fine=2)


@f_("coat_hooks", 1)
def coat_hooks(k, n):
    """Hangs; the coats reach down 1.1 m."""
    k.box((.90, .11, .022), (0, 0, .011), WOOD.of("7a4a28"), bevel=.005)
    for i in range(5):
        x = -.36 + i * .18
        k.tube([(x, .02, .02), (x, .03, .06), (x, .055, .075)], .006, BRASS, 7)
        k.tube([(x, -.02, .02), (x, -.045, .045), (x, -.025, .065)], .006, BRASS, 7)
    for x, c, l in ((-.36, FABRIC.of("c8a030"), .95), (.0, KNIT.of("4a5a6a"), .62)):
        k.loft([[(x + math.cos(a) * w, y, .085 + math.sin(a) * d) for a in [TAU * i / 14 for i in range(14)]][::-1] for y, w, d in ((-l, .19, .060), (-l * .5, .17, .065), (-.16, .15, .055), (-.05, .06, .035), (.02, .03, .022))][::-1], c)
        for s in (-1, 1):
            k.tube([(x + s * .12, -.13, .09), (x + s * .19, -.35, .10), (x + s * .185, -.62 if l > .7 else -.52, .10)], [.050, .052, .042], c.shade(.92), 9)
    k.tube([(.36, .05, .07), (.33, -.3, .07), (.36, -.55, .08)], .035, KNIT.of("a83a3a"), 6, flat=.4)
    k.tube([(.37, .05, .08), (.40, -.35, .09), (.39, -.72, .09)], .035, KNIT.of("a83a3a"), 6, flat=.4)


@f_("dog_bed", 1)
def dog_bed(k, n):
    k.tube([(math.cos(a) * .36, .085, math.sin(a) * .28) for a in [TAU * i / 26 for i in range(26)] if not 1.2 < a < 1.95], .085, FABRIC.of("6a5a4a"), 12)
    k.soft((.62, .09, .48), (0, .045, 0), CARPET.of("d8c8a8"), puff=.4, round_=.5, n=8)
    k.push((.12, .10, .08), (0, 35, 0))
    rod(k, (-.06, 0, 0), (.06, 0, 0), .012, Mat("stone", "e8dcc0"), 8)
    for s in (-1, 1):
        for z in (-.012, .012):
            k.ball(.016, (s * .066, 0, z), Mat("stone", "e8dcc0"), 10)
    k.pop()
    k.ball(.032, (-.16, .115, .10), FABRIC.of("c8d840"), 14)
    k.box((.16, .06, .002), (0, .09, .366), WHITE, bevel=0, fine=2)
    k.text("GUS", .040, (0, .09, .3675), BLACK, font=HEAVY, depth=0, fine=2)


@f_("barbecue", 2)
def barbecue(k, n):
    if n == 0:
        k.lathe([(0, .48), (.12, .49), (.24, .57), (.28, .70), (.285, .71)], (0, 0, 0), Mat("ceramic", "8a1a1a"), sides=30)
        k.lathe([(.287, .715), (.28, .80), (.22, .90), (.10, .955), (0, .965)], (0, 0, 0), Mat("ceramic", "8a1a1a"), sides=30)
        k.tube([(-.05, .96, 0), (-.045, 1.0, 0), (.045, 1.0, 0), (.05, .96, 0)], .011, WOOD.of("4a2a18"), 8)
        for i in range(3):
            a = TAU * i / 3 + .5
            rod(k, (math.cos(a) * .17, .54, math.sin(a) * .17), (math.cos(a) * .29, .03, math.sin(a) * .29), .012, STEEL, 8)
        for i in (0, 1):
            a = TAU * i / 3 + .5
            k.push((math.cos(a) * .29, .07, math.sin(a) * .29), (0, -math.degrees(a), 90))
            k.cyl(.07, .03, (0, 0, 0), BLACK, sides=18, bevel=.005)
            k.pop()
        k.lathe([(0, .18), (.15, .18), (.17, .20)], (0, 0, 0), STEEL, sides=22)
        k.cyl(.018, .012, (.12, .938, .08), STEEL, (20, 0, -20), sides=12, fine=2)
        return
    k.box((.66, .60, .46), (0, .42, 0), CAST, bevel=.008)
    for s in (-1, 1):
        k.box((.30, .48, .012), (s * .158, .42, .234), STEEL, bevel=.006)
        rod(k, (s * .03, .34, .262), (s * .03, .52, .262), .008, CHROME, 8)
        k.box((.30, .025, .42), (s * .50, .78, 0), WOOD.of("8a5a30"), bevel=.005)
        for z in (-.18, .18):
            k.push((s * .28, .06, z), (0, 0, 90))
            k.cyl(.06, .03, (0, 0, 0), BLACK, sides=16, bevel=.005)
            k.pop()
    k.box((.70, .13, .50), (0, .78, 0), CAST, bevel=.010)
    k.loft([[(-.35, y, -.25), (.35, y, -.25), (.35, y, z), (-.35, y, z)] for y, z in ((.85, .25), (.98, .22), (1.08, .05))][::-1], STEEL)
    rod(k, (-.24, .93, .275), (.24, .93, .275), .012, CHROME, 10)
    for i in range(4):
        k.cyl(.024, .025, (-.21 + i * .14, .78, .262), CHROME, (90, 0, 0), sides=16, bevel=.003)
    k.cyl(.045, .006, (0, 1.0, .205), WHITE, (62, 0, 0), sides=18, fine=2)


@f_("lawn_mower", 1)
def lawn_mower(k, n):
    r = PAINT.of("b8281c")
    k.loft([[(math.cos(a) * w, y, math.sin(a) * d + .02) for a in [TAU * i / 20 for i in range(20)]][::-1] for y, w, d in ((.05, .27, .33), (.17, .26, .32), (.21, .18, .24))], r)
    k.cyl(.10, .12, (0, .27, .04), CAST, sides=20)
    k.cyl(.095, .05, (0, .355, .04), r, sides=20, bevel=.012)
    k.box((.12, .07, .10), (.02, .30, -.09), DARK, bevel=.01)
    for x in (-1, 1):
        for z in (-.24, .27):
            k.push((x * .28, .09, z), (0, 0, 90))
            k.cyl(.09, .045, (0, 0, 0), RUBBER, sides=20, bevel=.008)
            k.cyl(.05, .048, (0, 0, 0), WHITE, sides=16, bevel=.002, fine=2)
            k.pop()
        k.tube([(x * .20, .17, -.24), (x * .20, .60, -.72), (x * .19, .98, -1.02)], .012, CHROME, 8)
    k.tube([(-.19, .98, -1.02), (-.15, 1.02, -1.06), (.15, 1.02, -1.06), (.19, .98, -1.02)], .015, BLACK, 8)
    rod(k, (-.19, .60, -.72), (.19, .60, -.72), .009, CHROME, 6)
    k.soft((.36, .30, .34), (0, .33, -.46), FABRIC.of("2a3a2a"), (-20, 0, 0), .3, .4, n=7)


@f_("garden_gnome", 3)
def garden_gnome(k, n):
    """At attention, fishing, and one that lost an argument. No face, only beard and hat: that's how they are here."""
    hat, coat = ["b8281c", "2a6a3a", "b8281c"][n], ["2456a8", "b87a2a", "2456a8"][n]
    k.lathe([(0, 0), (.085, 0), (.090, .015), (.070, .03)], (0, 0, 0), Mat("stone", "6a8a4a"), sides=18)
    for s in (-1, 1):
        k.soft((.050, .035, .080), (s * .030, .040, .018), PAINT.of("3a2416"), puff=.3, round_=.45, n=5)
    k.lathe([(.058, .05), (.072, .09), (.066, .14), (.040, .185)], (0, 0, 0), PAINT.of(coat), sides=18)
    k.lathe([(.0725, .085), (.0745, .09), (.0725, .10)], (0, 0, 0), PAINT.of("2a1a10"), sides=18)
    k.box((.020, .018, .006), (0, .0925, .0745), BRASS, bevel=.001, fine=2)
    for s in (-1, 1):
        k.tube([(s * .050, .165, 0), (s * .080, .125, .02), (s * .045, .105, .062)], [.018, .018, .014], PAINT.of(coat), 8)
    if n != 2:
        k.ball(.040, (0, .205, 0), PAINT.of("e0b090"), 14)
        k.soft((.075, .105, .045), (0, .165, .032), PAINT.of("f0ece4"), puff=.4, round_=.5, n=6)
        k.ball(.011, (0, .207, .042), PAINT.of("d89878"), 8)
        k.lathe([(.047, .218), (.044, .235), (.022, .30), (0, .355)], (0, 0, 0), PAINT.of(hat), sides=18)
    else:
        k.lathe([(.038, .186), (.030, .192), (.015, .180), (0, .188)], (0, 0, 0), Mat("stone", "d8d0c0"), sides=9)
        k.push((.16, .045, .10), (0, 40, 82))
        k.ball(.040, (0, 0, 0), PAINT.of("e0b090"), 12)
        k.lathe([(.047, .012), (.044, .03), (.022, .095), (0, .15)], (0, 0, 0), PAINT.of(hat), sides=16)
        k.pop()
    if n == 1:
        rod(k, (.045, .10, .065), (.06, .36, .22), .004, WOOD.of("8a5a30"), 6)
        rod(k, (.06, .36, .22), (.06, .06, .24), .0008, WHITE, 3)
        k.push((.06, .05, .24), (0, 0, 90))
        k.ball(.018, (0, 0, 0), Mat("chrome", "c87a4a"), 8, squash=(1.6, .8, .4))
        k.pop()


@f_("bird_cage", 1)
def bird_cage(k, n):
    k.cyl(.17, .03, (0, .015, 0), BRASS, sides=26)
    for i in range(24):
        a = TAU * i / 24
        k.tube([(math.cos(a) * .165, .03, math.sin(a) * .165), (math.cos(a) * .165, .30, math.sin(a) * .165), (math.cos(a) * .12, .40, math.sin(a) * .12), (0, .45, 0)], .0018, BRASS, 4, fine=0 if i % 2 == 0 else 1)
    for y in (.12, .30):
        k.tube([(math.cos(a) * .166, y, math.sin(a) * .166) for a in [TAU * i / 26 for i in range(26)]], .0024, BRASS, 5, close=True, fine=2)
    k.tube([(math.cos(a) * .022, .475 + math.sin(a) * .022, 0) for a in [TAU * i / 12 for i in range(12)]], .003, BRASS, 5, close=True)
    rod(k, (-.16, .17, 0), (.16, .17, 0), .005, WOOD.of("a87a4a"), 8)
    k.push((.03, .205, 0), (0, 0, 16))
    k.ball(.028, (0, 0, 0), FABRIC.of("e8d020"), 14, squash=(1, 1.25, .9))
    k.ball(.018, (.012, .040, 0), FABRIC.of("e8d020"), 12)
    k.lathe([(0, 0), (.005, 0), (0, .012)], (.029, .040, 0), PAINT.of("e87a20"), (0, 0, -90), 6)
    k.tube([(-.01, -.02, 0), (-.03, -.075, 0)], [.012, .005], FABRIC.of("a8a820"), 6)
    k.pop()


@f_("hot_tub", 1)
def hot_tub(k, n):
    o = [(math.cos(a), math.sin(a)) for a in [TAU * (i + .5) / 8 for i in range(8)]]
    for i in range(40):
        a = TAU * i / 40
        k.push((math.cos(a) * 1.0, .42, math.sin(a) * 1.0), (0, 90 - math.degrees(a), 0))
        k.box((TAU / 40 * .97, .84, .03), (0, 0, 0), WOOD.of("8a5a34").shade(.85 + .3 * k.r.random()), bevel=.004, fine=1)
        k.pop()
    if k.lod:
        k.cyl(1.01, .84, (0, .42, 0), WOOD.of("8a5a34"), sides=22, bevel=0)
    k.lathe([(1.03, .84), (1.05, .87), (1.0, .91), (.86, .90), (.82, .84), (.78, .40)], (0, 0, 0), PLASTIC.of("e0dcd0"), sides=34)
    k.cyl(.84, .004, (0, .78, 0), Mat("chrome", "3a8a9a"), sides=30, bevel=0)
    for i in range(26):
        a, q = k.r.uniform(0, TAU), k.r.uniform(.05, .75)
        k.ball(k.r.uniform(.02, .06), (math.cos(a) * q, .782, math.sin(a) * q), Mat("ceramic", "e8f4f4"), 8, squash=(1, .25, 1), fine=0 if i % 2 else 2)
    for y in (.15, .70):
        k.lathe([(1.018, y), (1.026, y + .015), (1.018, y + .03)], (0, 0, 0), CAST, sides=36, fine=2)
    for i in range(3):
        k.box((.60, .035, .26), (0, .16 + i * .20, 1.52 - i * .22), WOOD.of("8a5a34"), bevel=.004)
    for s in (-1, 1):
        k.push((s * .28, .30, 1.30), (-42, 0, 0))
        k.box((.035, .80, .16), (0, 0, 0), WOOD.of("7a4a28"), bevel=.004)
        k.pop()


@f_("tv_stand", 2)
def tv_stand(k, n):
    w = 1.5 if n == 0 else .8
    k.box((w, .035, .42), (0, .48, 0), ROOMWOOD, bevel=.005)
    k.box((w, .035, .42), (0, .07, 0), ROOMWOOD, bevel=.005)
    for x in ((-w / 2 + .02, -.25, .25, w / 2 - .02) if n == 0 else (-w / 2 + .02, w / 2 - .02)):
        k.box((.030, .38, .40), (x, .275, 0), ROOMWOOD, bevel=.004)
    k.box((w - .04, .38, .010), (0, .275, -.20), ROOMWOOD.shade(.7), bevel=0)
    for x in (-w / 2 + .08, w / 2 - .08):
        for z in (-.16, .16):
            k.cyl(.018, .055, (x, .027, z), BLACK, sides=10)
    if n == 0:
        for s in (-1, 1):
            k.box((.46, .35, .018), (s * .49, .275, .20), ROOMWOOD, bevel=.004)
            k.ball(.012, (s * .29, .275, .218), BRASS, 10)
    k.box((.38, .06, .28), (0, .12, .02), BLACK, bevel=.005)
    k.box((.08, .015, .002), (-.10, .12, .1615), glow("40c0ff", .8), bevel=0, fine=2)
    for i in range(9):
        k.box((.016, .19, .135), (-.16 + i * .022, .185, .08), PLASTIC.of(["b82a20", "1a1a1c", "2456a8", "e8c01c", "3a8a4a"][i % 5]), (0, 0, 0), bevel=.001, fine=0 if i % 2 == 0 else 2)
