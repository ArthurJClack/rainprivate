"""What shops, bars, garages, clinics and offices still missed. Standing things: origin on the floor in the middle, front +z.
What hangs on a wall: origin at the middle of its back."""
import math

from kit import CARD, CAST, CERAMIC, CHROME, CLOTH, CONCRETE, FABRIC, FOAM, GLASS, LEATHER, PAINT, PAPER, PLASTIC, RAW, ROOMWOOD, RUBBER, RUST, STEEL, STONE, TILE, WOOD, ZINC, Mat, glow
from . import model
from .rough import WHITE, lay
from .tools import BRASS, HEAVY, SANS, TAU, flat, ring, rod

BLACK = PLASTIC.of("17181a")
DARK = Mat("chrome", "101214")
VINYL = Mat("vinyl", "7a1f1f")
FELT = Mat("fabric", "1f6a42")
RED = PAINT.of("b8281c")


def f_(name, n):
    return model("furniture", name, n)


def loop(k, pts, r, mat, sides=6, fine=0):
    k.tube(pts, r, mat, sides, close=True, fine=fine)


def round_(cx, cy, cz, r, n=18, plane="xz"):
    a = [TAU * i / n for i in range(n)]
    if plane == "xz":
        return [(cx + math.cos(t) * r, cy, cz + math.sin(t) * r) for t in a]
    return [(cx + math.cos(t) * r, cy + math.sin(t) * r, cz) for t in a]


def wheel(k, at, r, w, mat=RUBBER, fine=0):
    k.push(at, (0, 0, 90))
    k.cyl(r, w, (0, 0, 0), mat, sides=16, bevel=.004, fine=fine)
    k.cyl(r * .5, w * 1.06, (0, 0, 0), STEEL, sides=12, bevel=0, fine=2)
    k.pop()


# --------------------------------------------------------------------------------------------------------------- the games
@f_("arcade", 4)
def arcade(k, n):
    """Crab, ship, race, and a dead one."""
    side = [(-.38, 0), (.36, 0), (.36, .80), (.44, .95), (.44, 1.02), (.16, 1.12), (.06, 1.52), (.28, 1.62), (.28, 1.86), (-.38, 1.90)]
    c = PAINT.of(["1a2a5a", "2a1a3a", "7a1a1a", "2a2c2e"][n])
    for s in (-1, 1):
        k.push((s * .33, 0, 0), (0, -90, 0))
        k.cut(side, .024, (0, 0, 0), c, bevel=.004)
        k.pop()
        o = [(z, y) for z, y in side]
        v = [(s * .3425, y, z) for z, y in o]
        g = tuple(range(len(v)))
        k.add(v, [g[::-1] if s > 0 else g], Mat("paper", (1, 1, 1), wear=.4), [[((z + .38) / .82, y / 1.9) for z, y in (o[::-1] if s > 0 else o)]], prints=["arcade_side"]) if n != 3 else None
    k.box((.64, .74, .03), (0, .43, .345), c, bevel=.003)
    for x in (-.09, .09):
        k.box((.11, .16, .010), (x, .46, .364), STEEL, bevel=.003)
        k.box((.028, .040, .006), (x, .48, .371), glow("ff5a30", 1.2 if n != 3 else 0), bevel=.001, fine=2)
    k.push((0, 1.045, .30), (20, 0, 0))
    k.box((.64, .025, .32), (0, 0, 0), BLACK, bevel=.003)
    if n == 2:
        k.push((0, .07, .02), (62, 0, 0))
        loop(k, round_(0, 0, 0, .125), .014, BLACK, 8)
        for a in (90, 210, 330):
            rod(k, (0, 0, 0), (math.cos(math.radians(a)) * .12, 0, math.sin(math.radians(a)) * .12), .010, BLACK, 6)
        k.pop()
    else:
        for q, col in ((-.16, "d8281c"), (.12, "e8c01c")):
            rod(k, (q - .06, .01, .02), (q - .06, .075, .02), .006, STEEL, 6)
            k.ball(.021, (q - .06, .085, .02), PLASTIC.of(col), 12)
            for i in range(4):
                k.cyl(.016, .014, (q + .02 + i % 2 * .045, .018, -.01 + i // 2 * .05), PLASTIC.of(["e8c01c", "2a8ad0"][i % 2]), sides=12, bevel=.003, fine=1)
    k.pop()
    k.push((0, 1.315, .105), (-14, 0, 0))
    k.box((.64, .46, .02), (0, 0, -.012), BLACK, bevel=0)
    if n == 3:
        k.box((.46, .35, .004), (0, 0, .001), DARK, bevel=0)
        for i in range(7):
            a = TAU * i / 7
            k.tube([(.05, .03, .004), (.05 + math.cos(a) * .08, .03 + math.sin(a) * .09, .004), (.05 + math.cos(a + .2) * .16, .03 + math.sin(a + .2) * .14, .004)], .0011, WHITE, 3, fine=1)
        k.pane(.30, .10, (0, -.12, .006), "outoforder", (0, 0, 4))
    else:
        k.pane(.48, .37, (0, 0, .002), ["arcade_crab", "arcade_ship", "arcade_race"][n], shine=1.4)
    k.pop()
    k.box((.64, .22, .02), (0, 1.74, .275), BLACK, bevel=0)
    k.pane(.62, .20, (0, 1.74, .2865), "arcade_marquee", shine=1.3 if n != 3 else 0)
    k.box((.66, .02, .66), (0, 1.885, -.05), c, bevel=.003)
    k.box((.64, 1.88, .02), (0, .94, -.37), BLACK, bevel=0)


@f_("pinball", 2)
def pinball(k, n):
    c = PAINT.of(["1a3a5a", "5a1a1a"][n])
    for x in (-.25, .25):
        for z, y in ((-.55, .62), (.55, .50)):
            rod(k, (x, 0, z), (x, y, z), .020, CHROME, 6)
            k.cyl(.028, .015, (x, .0075, z), RUBBER, sides=10, fine=2)
    k.push((0, .78, 0), (6, 0, 0))
    k.box((.58, .30, 1.30), (0, -.02, 0), c, bevel=.008)
    k.pane(.50, 1.16, (0, .1315, .02), "pinball_field", (-90, 0, 0), shine=.5)
    for s in (-1, 1):
        k.box((.03, .03, 1.32), (s * .28, .145, 0), CHROME, bevel=.004)
    k.box((.58, .05, .04), (0, .14, .645), CHROME, bevel=.006)
    for x, z, col in ((-.08, -.30, "ff4030"), (.08, -.22, "40c0ff"), (-.01, -.10, "ffd030")):
        k.cyl(.034, .035, (x, .15, z), glow(col, 1.2), sides=16, bevel=.004)
    for s in (-1, 1):
        k.push((s * .075, .142, .44), (0, s * 28, 0))
        k.box((.10, .014, .018), (-s * .035, 0, 0), WHITE, bevel=.004)
        k.pop()
        k.cyl(.016, .02, (s * .297, .06, .55), PLASTIC.of("d8281c"), (0, 0, 90), sides=12, fine=2)
    k.ball(.0135, (.03, .146, .10), CHROME, 10)
    rod(k, (.21, .04, .65), (.21, .04, .74), .006, CHROME, 6)
    k.ball(.018, (.21, .04, .75), BLACK, 10)
    k.box((.10, .13, .01), (-.02, -.04, .652), STEEL, bevel=.003, fine=2)
    k.pop()
    k.box((.66, .64, .20), (0, 1.30, -.58), c, bevel=.010)
    k.pane(.60, .54, (0, 1.32, -.4790), "pinball_back", shine=1.3)


@f_("slot_machine", 2)
def slot_machine(k, n):
    c = PAINT.of(["8a1a22", "1a1c2a"][n])
    k.box((.56, .62, .50), (0, .31, 0), ROOMWOOD, bevel=.008)
    k.box((.54, .86, .44), (0, 1.05, 0), c, bevel=.03)
    k.push((0, 1.20, .222))
    k.box((.44, .30, .012), (0, 0, 0), CHROME, bevel=.006)
    k.pane(.40, .26, (0, 0, .0068), "slots" if n == 0 else "slot_glass", shine=1.2)
    k.pop()
    k.box((.48, .20, .02), (0, 1.60, .10), BLACK, bevel=.006)
    k.pane(.46, .18, (0, 1.60, .1108), "slot_glass", shine=1.3)
    k.push((0, .93, .26), (24, 0, 0))
    k.box((.50, .03, .17), (0, 0, 0), CHROME, bevel=.006)
    for i in range(5):
        k.box((.055, .016, .055), (-.17 + i * .085, .02, .02), glow(["ffd040", "ff6030", "40d0ff", "60ff80", "ff4060"][i], .9), bevel=.004)
    k.pop()
    k.box((.40, .07, .16), (0, .70, .28), CHROME, bevel=.02)
    k.box((.34, .02, .10), (0, .73, .29), DARK, bevel=0, fine=2)
    for i in range(9):
        k.cyl(.015, .003, (k.r.uniform(-.13, .13), .742 + i % 2 * .003, .29 + k.r.uniform(-.03, .03)), BRASS, sides=10, bevel=0, fine=1)
    if n == 0:
        k.tube([(.28, .98, 0), (.33, .98, 0), (.34, 1.05, .02), (.34, 1.40, .04)], .014, CHROME, 8)
        k.ball(.035, (.34, 1.42, .04), PLASTIC.of("d8281c"), 14)
    k.cyl(.035, .09, (0, 1.76, .10), glow("ffb030", 1.8), sides=14)


@f_("poker_table", 1)
def poker_table(k, n):
    def o(w, d):
        return [(math.copysign(w - d, math.cos(a)) + math.cos(a) * d, math.sin(a) * d) for a in [TAU * (i + .5) / 28 for i in range(28)]]
    flat(k, o(1.10, .60), .06, .70, WOOD.of("4a2814"), .008)
    flat(k, o(.98, .48), .008, .758, FELT, .001)
    loop(k, [(x, .765, z) for x, z in o(1.05, .55)], .055, Mat("vinyl", "1c1a1a"), 10)
    k.pane(1.5, .70, (0, .7672, 0), "felt_table", (-90, 0, 0), gloss=0)
    for s in (-1, 1):
        k.box((.14, .62, .50), (s * .60, .37, 0), WOOD.of("4a2814"), bevel=.01)
        k.box((.20, .06, .76), (s * .60, .03, 0), WOOD.of("4a2814"), bevel=.01)
    for i in range(12):
        x, z = k.r.uniform(-.5, .5), k.r.uniform(-.25, .25)
        for j in range(k.r.randint(2, 6)):
            k.cyl(.0195, .0034, (x, .770 + j * .0036, z), PLASTIC.of(["b8281c", "2456a8", "e8e4d8", "1a1a1c", "2a7a4a"][i % 5]), sides=12, bevel=0, fine=0 if j < 2 else 2)
    for i, c in enumerate(("card_cedar", "card_tern", "card_north")):
        k.pane(.063, .088, (-.09 + i * .075, .7685, .0), c, (-90, 0, 0))
    for i in range(6):
        a = TAU * (i + .5) / 6
        k.lathe([(0, .772), (.036, .772), (.04, .784), (.034, .784)], (math.cos(a) * .92, 0, math.sin(a) * .42), BRASS, sides=14, fine=2)


@f_("dartboard", 1)
def dartboard(k, n):
    k.box((.56, .62, .04), (0, 0, .02), WOOD.of("3a2214"), bevel=.004)
    for s in (-1, 1):
        k.push((s * .28, 0, .035), (0, s * 62, 0))
        k.box((.28, .62, .025), (s * .14, 0, 0), WOOD.of("3a2214"), bevel=.004)
        k.box((.23, .54, .002), (s * .14, 0, .0135), DARK, bevel=0, fine=2)
        k.pop()
    k.cyl(.228, .035, (0, 0, .055), BLACK, (90, 0, 0), sides=34, bevel=.003)
    o = ring(.226, 34)
    k.add([(x, y, .0732) for x, y in o], [tuple(range(len(o)))], Mat("paper", (1, 1, 1), wear=.3), [[(x / .452 + .5, y / .452 + .5) for x, y in o]], prints=["dartboard"])
    for x, y, c in ((.02, .06, "d8281c"), (-.07, .10, "d8281c"), (.10, -.05, "2456a8")):
        rod(k, (x, y, .073), (x + .005, y + .008, .12), .0035, BRASS, 6)
        rod(k, (x + .005, y + .008, .12), (x + .01, y + .016, .16), .002, BLACK, 5)
        for a in (0, 90):
            k.box((.030, .0008, .032), (x + .0115, y + .018, .172), PLASTIC.of(c), (0, 0, a), bevel=0)


@f_("cue_rack", 1)
def cue_rack(k, n):
    for y in (-.55, .42):
        k.box((.50, .09, .06), (0, y, .03), WOOD.of("3a2214"), bevel=.006)
    k.box((.50, 1.06, .012), (0, -.06, .006), WOOD.of("4a2a18"), bevel=.003)
    for i in range(5):
        if i == 3:
            continue
        x = -.20 + i * .10
        rod(k, (x, -.52, .045), (x, .20, .045), .0145, WOOD.of("2a1610"), 8, .010)
        rod(k, (x, .20, .045), (x, .92, .045), .010, WOOD.of("d8b078"), 8, .006)
        k.cyl(.0062, .02, (x, .93, .045), WHITE, sides=8, bevel=0, fine=2)
    for i in range(8):
        k.ball(.0285, (-.21 + i * .06, .50, .05), CERAMIC.of(["e8c01c", "2456a8", "b8281c", "5a2a7a", "e8781c", "2a7a4a", "7a2a1c", "1a1a1c"][i]), 12)


# -------------------------------------------------------------------------------------------------------------- the garage
@f_("tool_chest", 3)
def tool_chest(k, n):
    """Rolling and shut, with a drawer out, a tall double."""
    c = PAINT.of(["b8281c", "1f4a8a", "1c1e20"][n])
    w, h = (.70, .86) if n < 2 else (1.05, .86)
    for x in (-1, 1):
        for z in (-1, 1):
            wheel(k, (x * (w / 2 - .07), .06, z * .16), .06, .035)
    k.box((w, h - .13, .46), (0, .13 + (h - .13) / 2, 0), c, bevel=.008)
    rows = 5
    cols = 1 if n < 2 else 2
    for i in range(rows):
        for j in range(cols):
            cw = w / cols
            x = -w / 2 + cw * (j + .5)
            y, dh = .20 + i * .135, .125
            out = .24 if n == 1 and i == 3 else 0
            k.box((cw - .03, dh, .018), (x, y + .03, .235 + out), c.shade(1.1), bevel=.004)
            k.box((cw - .06, .018, .022), (x, y + .078, .247 + out), CHROME, bevel=.004)
            if out:
                k.box((cw - .06, .008, out), (x, y - .01, .235 + out / 2), STEEL, bevel=0)
                for s in (-1, 1):
                    k.box((.008, .08, out), (x + s * (cw / 2 - .03), y + .03, .235 + out / 2), STEEL, bevel=0)
                for q in range(9):
                    rod(k, (x - .26 + q * .06, y + .008, .27), (x - .26 + q * .06, y + .008, .30 + q * .012), .007, CHROME, 6, fine=0 if q % 2 == 0 else 2)
    k.box((w + .01, .02, .47), (0, h + .01, 0), RUBBER, bevel=.003)
    if n != 1:
        k.box((w * .96, .34, .36), (0, h + .19, -.03), c, bevel=.008)
        for i in range(3):
            k.box((w * .90, .085, .012), (0, h + .085 + i * .095, .155), c.shade(1.1), bevel=.003)
            k.box((w * .86, .014, .018), (0, h + .117 + i * .095, .163), CHROME, bevel=.003, fine=2)
    k.tube([(-w / 2, .80, -.12), (-w / 2 - .05, .80, -.12), (-w / 2 - .05, .80, .12), (-w / 2, .80, .12)], .012, CHROME, 8)
    k.pane(.12, .08, (w * .30, .27, .2446), "sticker_%d" % n, (0, 0, 7))


@f_("car_lift", 1)
def car_lift(k, n, up=0.0):
    """up: how far off the floor its arms are."""
    c = PAINT.of("2456a8")
    for s in (-1, 1):
        k.box((.30, 3.0, .10), (s * 1.55, 1.50, -.12), c, bevel=.006)
        for z in (-.07, .07):
            k.box((.06, 3.0, .12), (s * 1.55 + (.12 if z > 0 else -.12), 1.50, -.02), c, bevel=.004)
        k.box((.50, .025, .60), (s * 1.55, .0125, -.02), STEEL, bevel=.003)
        for x in (-.2, .2):
            for z in (-.24, .20):
                k.bolt((s * 1.55 + x, .028, z), .018)
        k.box((.17, .60, .14), (s * 1.50, .55 + up, .02), YEL, bevel=.006)
        for z, a in ((.75, -28), (-.75, 28)):
            k.push((s * 1.40, .30 + up, .02), (0, s * a, 0))
            k.box((.09, .09, .62), (-s * .10, 0, math.copysign(.32, z)), YEL, bevel=.006)
            k.box((.07, .07, .44), (-s * .10, 0, math.copysign(.76, z)), STEEL, bevel=.004)
            k.cyl(.065, .05, (-s * .10, .06, math.copysign(.95, z)), RUBBER, sides=16, bevel=.004)
            k.pop()
    k.box((3.2, .10, .14), (0, 3.02, -.10), c, bevel=.006)
    k.box((.18, .34, .20), (1.78, 1.45, -.10), PAINT.of("2a2c30"), bevel=.012)
    k.cyl(.08, .28, (1.78, 1.78, -.10), PAINT.of("2a2c30"), sides=18)
    for i, q in enumerate(("2a9a4a", "b8281c")):
        k.cyl(.018, .015, (1.74 + i * .08, 1.52, .006), PLASTIC.of(q), (90, 0, 0), sides=12, fine=2)
    k.tube([(1.72, 1.90, -.10), (1.66, 2.3, -.12), (1.58, 2.94, -.14)], .009, RUBBER, 6)


YEL = PAINT.of("e0a81c")


@f_("tire_rack", 1)
def tire_rack(k, n):
    for x in (-.95, .95):
        for z in (-.18, .18):
            k.box((.04, 1.9, .04), (x, .95, z), PAINT.of("2456a8"), bevel=.003)
    for y in (.16, .92, 1.68):
        for z in (-.18, .18):
            k.box((1.9, .05, .03), (0, y, z), YEL, bevel=.003)
        for i in range(8 if y < 1.6 else 0):
            r = .31
            k.push((-.80 + i * .228, y + r - .045, 0), (0, 0, 90))
            k.lathe([(.20, -.085), (.27, -.10), (r, -.085), (r + .006, 0), (r, .085), (.27, .10), (.20, .085)], (0, 0, 0), RUBBER, sides=20 if k.lod == 0 else 14)
            k.lathe([(.20, .085), (.19, 0), (.20, -.085)], (0, 0, 0), BLACK, sides=14, fine=1)
            for q in (-.04, .04):
                k.lathe([(r + .001, q - .006), (r + .008, q), (r + .001, q + .006)], (0, 0, 0), DARK, sides=20, fine=1)
            k.pop()


@f_("engine_stand", 2)
def engine_stand(k, n):
    c = PAINT.of("b8281c")
    k.box((.08, .08, .90), (0, .12, .10), c, bevel=.005)
    k.box((.80, .08, .08), (0, .12, .52), c, bevel=.005)
    k.box((.40, .08, .08), (0, .12, -.34), c, bevel=.005)
    for x, z in ((-.38, .52), (.38, .52), (-.18, -.34), (.18, -.34)):
        wheel(k, (x, .05, z), .05, .035)
    k.box((.08, .74, .08), (0, .50, -.30), c, (-6, 0, 0), bevel=.005)
    k.cyl(.05, .22, (0, .84, -.24), STEEL, (90, 0, 0), sides=14)
    k.cyl(.10, .02, (0, .84, -.12), c, (90, 0, 0), sides=18)
    if n == 0:
        motor(k, (0, .84, .20))


def motor(k, at):
    """A V8 with its headers on, without a gearbox."""
    k.push(at)
    k.box((.28, .30, .50), (0, -.03, 0), CAST, bevel=.014)
    k.box((.22, .14, .48), (0, -.24, 0), BLACK, bevel=.02)
    for s in (-1, 1):
        k.push((s * .13, .16, 0), (0, 0, -s * 42))
        k.box((.17, .16, .48), (0, .02, 0), Mat("cast", "9a9c98"), bevel=.010)
        k.box((.14, .06, .46), (0, .13, 0), RED, bevel=.016)
        k.box((.05, .003, .30), (0, .1612, 0), CHROME, bevel=0, fine=2)
        for i in range(4):
            k.cyl(.012, .05, (s * .10, .03, -.17 + i * .115), WHITE, (0, 0, 90), sides=8, fine=1)
        k.pop()
        for i in range(4):
            k.tube([(s * .20, .08, -.17 + i * .115), (s * .29, .04, -.17 + i * .115), (s * .30, -.10, -.14 + i * .08)], .021, RUST, 8)
        rod(k, (s * .30, -.10, -.17), (s * .30, -.13, .22), .028, RUST, 10)
    k.box((.13, .10, .34), (0, .22, 0), STEEL, bevel=.014)
    k.cyl(.10, .05, (0, .30, 0), CHROME, sides=22)
    k.cyl(.085, .03, (0, -.10, .27), STEEL, (90, 0, 0), sides=20)
    k.cyl(.055, .03, (.13, .12, .27), STEEL, (90, 0, 0), sides=16)
    k.cyl(.065, .14, (-.17, .16, .20), Mat("cast", "9a9c98"), (90, 0, 0), sides=16)
    loop(k, [(-.05, -.18, .29), (.07, -.16, .29), (.18, .14, .29), (.12, .18, .29), (-.16, .22, .29), (-.23, .15, .29)], .008, RUBBER, 5)
    k.pop()


@f_("engine_hoist", 1)
def engine_hoist(k, n):
    c = YEL
    for s in (-1, 1):
        k.push((s * .20, .14, .25), (0, s * 11, 0))
        k.box((.07, .07, 1.30), (0, 0, 0), c, bevel=.005)
        k.pop()
        wheel(k, (s * .33, .06, .86), .06, .04)
        wheel(k, (s * .12, .06, -.38), .06, .04)
        rod(k, (s * .16, .16, .05), (s * .03, 1.05, -.36), .018, c, 6)
    k.box((.10, 1.45, .10), (0, .86, -.40), c, bevel=.006)
    k.push((0, 1.52, -.40), (-14, 0, 0))
    k.box((.08, .09, 1.25), (0, 0, .55), c, bevel=.006)
    k.pop()
    k.cyl(.035, .46, (0, 1.12, -.16), CAST, (24, 0, 0), sides=14)
    rod(k, (0, 1.30, -.07), (0, 1.62, .10), .016, CHROME, 8)
    top = 1.52 + math.sin(math.radians(14)) * 1.13
    for i in range(7):
        k.push((0, top - .06 - i * .035, .70), (0, 90 * (i % 2), 0))
        loop(k, [(math.cos(a) * .012, math.sin(a) * .023, 0) for a in [TAU * j / 10 for j in range(10)]], .0035, STEEL, 5, fine=2)
        k.pop()
    k.tube([(0, top - .30, .70), (0, top - .36, .70), (.035, top - .40, .70), (.03, top - .45, .70), (-.02, top - .45, .70), (-.03, top - .41, .70)], [.010, .012, .014, .014, .010, .004], CAST, 8)


@f_("air_compressor", 1)
def air_compressor(k, n):
    c = PAINT.of("b8281c")
    k.push((0, .33, 0), (0, 0, 90))
    k.lathe([(0, -.52), (.10, -.51), (.17, -.45), (.18, -.40), (.18, .40), (.17, .45), (.10, .51), (0, .52)], (0, 0, 0), c, sides=24)
    k.pop()
    for s in (-1, 1):
        wheel(k, (-.36, .09, s * .20), .09, .05)
        k.box((.05, .18, .05), (.36, .09, s * .10), RUBBER, bevel=.006)
    k.box((.72, .015, .28), (0, .52, 0), c, bevel=.003)
    k.cyl(.10, .26, (.20, .63, 0), CAST, (0, 0, 90), sides=18)
    k.box((.16, .20, .16), (-.16, .63, 0), CAST, bevel=.012)
    for i in range(5):
        k.box((.18, .008, .18), (-.16, .60 + i * .030, 0), CAST.shade(1.4), bevel=.002, fine=1)
    k.lathe([(.17, .0), (.185, .008), (.185, .03), (.17, .038)], (-.16, .64, .125), CAST, (90, 0, 0), 26)
    for i in range(3):
        a = TAU * i / 3
        rod(k, (-.16, .64, .145), (-.16 + math.cos(a) * .175, .64 + math.sin(a) * .175, .145), .010, CAST, 6)
    for i, y in enumerate((.40, .44)):
        k.cyl(.030, .02, (.05 + i * .10, y, .19), WHITE, (90, 0, 0), sides=16, fine=1)
    k.tube([(-.52, .36, -.12), (-.62, .55, -.12), (-.62, .55, .12), (-.52, .36, .12)], .013, BLACK, 8)
    for i in range(4):
        loop(k, round_(.50, .60 + i * .018, .05, .13), .009, RUBBER.of("e8a01c"), 5, fine=0 if i % 2 == 0 else 1)


@f_("jack", 3)
def jack(k, n):
    """Floor jack, bottle, a pair of stands."""
    if n == 0:
        for s in (-1, 1):
            k.push((s * .10, .10, 0), (0, 90, 0))
            k.cut([(-.32, -.04), (.30, -.05), (.32, .02), (.05, .05), (-.32, .02)], .012, (0, 0, 0), RED, bevel=.003)
            k.pop()
            wheel(k, (s * .125, .045, -.27), .045, .03, STEEL)
            wheel(k, (s * .125, .035, .28), .035, .03, STEEL)
        k.push((0, .10, -.05), (-9, 0, 0))
        k.box((.09, .035, .40), (0, .03, .10), RED, bevel=.005)
        k.pop()
        k.cyl(.05, .03, (0, .19, .24), CAST, sides=16)
        rod(k, (0, .12, .20), (0, .13, -.12), .03, CHROME, 10)
        rod(k, (0, .15, .27), (0, .95, .75), .014, CHROME, 8)
        rod(k, (0, .72, .612), (0, .97, .762), .020, RUBBER, 8)
    elif n == 1:
        k.box((.13, .02, .12), (0, .01, 0), RED, bevel=.003)
        k.cyl(.048, .14, (0, .09, 0), RED, sides=18)
        k.cyl(.026, .06, (0, .18, 0), CHROME, sides=14)
        k.cyl(.020, .02, (0, .22, 0), CAST, sides=8)
        rod(k, (.05, .04, 0), (.09, .10, 0), .012, CAST, 8)
    else:
        for s in (-1, 1):
            k.push((s * .16, 0, 0))
            for a in range(4):
                b = TAU * (a + .5) / 4
                k.tube([(math.cos(b) * .13, 0, math.sin(b) * .13), (math.cos(b) * .03, .26, math.sin(b) * .03)], .010, RED, 6)
            loop(k, [(math.cos(TAU * (a + .5) / 4) * .125, .015, math.sin(TAU * (a + .5) / 4) * .125) for a in range(4)], .008, RED, 5)
            k.box((.055, .08, .055), (0, .28, 0), RED, bevel=.004)
            k.box((.026, .20, .022), (0, .36, 0), CAST, bevel=.003)
            k.cut([(-.05, .03), (-.035, 0), (.035, 0), (.05, .03), (.03, .012), (-.03, .012)], .04, (0, .46, 0), CAST)
            k.pop()


# ------------------------------------------------------------------------------------------------------------- chairs, care
@f_("barber_chair", 2)
def barber_chair(k, n):
    """A barber's, a tattooist's."""
    m = VINYL if n == 0 else Mat("vinyl", "1c1c1e")
    k.lathe([(0, 0), (.32, 0), (.33, .015), (.10, .05), (.06, .07), (.055, .38), (0, .38)], (0, 0, 0), CHROME, sides=28)
    k.soft((.54, .13, .52), (0, .47, .02), m, puff=.25, round_=.25, n=8)
    k.push((0, .50, -.24), (-14 if n == 0 else -34, 0, 0))
    k.soft((.52, .62, .12), (0, .34, 0), m, puff=.25, round_=.25, n=8)
    k.soft((.28, .16, .10), (0, .75, .01), m, puff=.3, round_=.35, n=6)
    for i in range(6):
        k.ball(.010, (-.12 + i % 3 * .12, .24 + i // 3 * .18, .064), CHROME, 8, squash=(1, 1, .4), fine=1)
    k.pop()
    for s in (-1, 1):
        k.tube([(s * .30, .42, -.18), (s * .31, .68, -.18), (s * .31, .70, .18), (s * .30, .46, .20)], .016, CHROME, 8)
        k.soft((.07, .05, .36), (s * .31, .72, 0), m, puff=.3, round_=.4, n=6)
        k.tube([(s * .16, .40, .26), (s * .17, .24, .42), (s * .15, .14, .50)], .013, CHROME, 8)
    k.push((0, .15, .52), (28, 0, 0))
    k.box((.36, .02, .16), (0, 0, 0), CHROME, bevel=.004)
    for i in range(5):
        k.box((.30, .006, .008), (0, .012, -.05 + i * .025), RUBBER, bevel=0, fine=2)
    k.pop()
    if n == 0:
        k.tube([(.10, .12, -.10), (.26, .16, -.20), (.34, .20, -.22)], .012, CHROME, 8)


@f_("hospital_bed", 2)
def hospital_bed(k, n):
    """Made; slept in."""
    f = PLASTIC.of("d8dcd8")
    k.box((.80, .07, 1.80), (0, .40, 0), STEEL, bevel=.01)
    for x in (-.34, .34):
        for z in (-.78, .78):
            rod(k, (x, .10, z), (x, .40, z), .022, STEEL, 8)
            wheel(k, (x, .06, z), .06, .035)
    k.box((.86, .12, 1.10), (0, .54, .36), WHITE, bevel=.03)
    k.push((0, .50, -.20), (32, 0, 0))
    k.box((.86, .12, .82), (0, .04, -.40), WHITE, bevel=.03)
    k.soft((.54, .12, .34), (0, .15, -.62), FABRIC.of("f0f2f4"), puff=.4, round_=.4, n=8)
    k.pop()
    if n == 0:
        k.box((.90, .02, 1.00), (0, .61, .40), FABRIC.of("a8c8d0"), bevel=.006)
        for s in (-1, 1):
            k.box((.01, .20, 1.00), (s * .45, .515, .40), FABRIC.of("a8c8d0"), bevel=.003)
    else:
        lay(k, 1.0, .95, .16, FABRIC.of("a8c8d0"), (.08, .60, .42), 12, 1.0, 16, 14)
    for z, h in ((-1.0, 1.05), (1.0, .82)):
        k.box((.86, h - .36, .04), (0, .36 + (h - .36) / 2, z * .96), f, bevel=.02)
    for s in (-1, 1):
        for y in (.72, .82):
            rod(k, (s * .47, y, -.45), (s * .47, y, .25), .012, f, 8)
        for z in (-.45, -.10, .25):
            rod(k, (s * .47, .44, z), (s * .47, .82, z), .011, f, 8)
    k.box((.30, .20, .003), (0, .62, .9825), PAPER, bevel=0, fine=2)


@f_("exam_table", 1)
def exam_table(k, n):
    k.box((.62, .60, 1.30), (0, .32, 0), PLASTIC.of("d0d4cc"), bevel=.012)
    for i in range(2):
        for j in range(2):
            k.box((.012, .24, .56), (.315, .19 + i * .27, -.31 + j * .62), PLASTIC.of("e8ece4"), bevel=.004)
            k.box((.014, .015, .16), (.325, .28 + i * .27, -.31 + j * .62), CHROME, bevel=.003, fine=2)
    k.soft((.66, .10, 1.20), (0, .68, .12), Mat("vinyl", "4a7a7a"), puff=.12, round_=.12, n=8)
    k.push((0, .66, -.46), (38, 0, 0))
    k.soft((.66, .10, .56), (0, .06, -.25), Mat("vinyl", "4a7a7a"), puff=.12, round_=.15, n=7)
    k.box((.50, .003, .52), (0, .118, -.25), PAPER, bevel=0)
    k.pop()
    k.box((.50, .003, 1.16), (0, .737, .14), PAPER, bevel=0)
    k.box((.40, .03, .20), (0, .16, .76), CHROME, bevel=.004)


@f_("iv_stand", 1)
def iv_stand(k, n):
    for i in range(5):
        a = TAU * i / 5
        rod(k, (0, .08, 0), (math.cos(a) * .27, .055, math.sin(a) * .27), .012, CHROME, 8)
        k.ball(.024, (math.cos(a) * .27, .024, math.sin(a) * .27), BLACK, 8)
    rod(k, (0, .07, 0), (0, 1.95, 0), .011, CHROME, 10)
    for s in (-1, 1):
        k.tube([(0, 1.93, 0), (s * .10, 1.95, 0), (s * .13, 1.92, 0), (s * .15, 1.95, 0)], .005, CHROME, 6)
    k.soft((.12, .20, .035), (.13, 1.79, 0), Mat("chrome", "d8ecf4", glass=True), puff=.4, round_=.3, n=6)
    k.box((.08, .09, .001), (.13, 1.80, .0186), PAPER, bevel=0)
    k.text("SALINE", .017, (.13, 1.80, .0196), BLACK, font=HEAVY, depth=0, fine=1)
    k.tube([(.13, 1.69, 0), (.12, 1.50, .01), (.05, 1.25, .05), (.16, .95, .08), (.30, .85, .05)], .0025, GLASS, 5)
    k.box((.13, .19, .11), (0, 1.18, .07), WHITE, bevel=.012)
    k.box((.09, .05, .003), (0, 1.22, .1265), glow("60e0a0", .9), bevel=0)


@f_("wheelchair", 1)
def wheelchair(k, n):
    m = CHROME
    for s in (-1, 1):
        k.push((s * .29, .30, -.10), (0, 0, 90))
        loop(k, round_(0, 0, 0, .29, 30), .013, RUBBER, 8)
        loop(k, round_(0, s * -.03, 0, .25, 26), .006, m, 6)
        k.cyl(.028, .05, (0, 0, 0), m, sides=12)
        for i in range(14):
            a = TAU * i / 14
            rod(k, (math.cos(a) * .025, 0, math.sin(a) * .025), (math.cos(a) * .28, 0, math.sin(a) * .28), .0018, m, 3, fine=0 if i % 2 == 0 else 1)
        k.pop()
        wheel(k, (s * .24, .09, .32), .09, .03)
        k.tube([(s * .24, .95, -.36), (s * .24, .93, -.24), (s * .24, .50, -.20), (s * .24, .14, -.18)], .012, m, 8)
        k.tube([(s * .24, .73, -.21), (s * .24, .73, .14), (s * .24, .50, .20), (s * .24, .16, .32)], .012, m, 8)
        k.tube([(s * .24, .50, -.20), (s * .24, .50, .24), (s * .20, .14, .46)], .012, m, 8)
        k.box((.05, .03, .26), (s * .24, .75, -.02), BLACK, bevel=.008)
        rod(k, (s * .24, .95, -.38), (s * .24, .95, -.27), .017, RUBBER, 8)
        k.box((.15, .012, .13), (s * .11, .12, .48), CAST, (-16, 0, 0), bevel=.003)
    rod(k, (-.22, .17, -.15), (.22, .47, -.15), .010, m, 6)
    rod(k, (.22, .17, -.13), (-.22, .47, -.13), .010, m, 6)
    k.soft((.46, .05, .42), (0, .50, .02), Mat("vinyl", "1c2434"), puff=.2, round_=.2, n=7)
    k.box((.46, .38, .014), (0, .74, -.205), Mat("vinyl", "1c2434"), (-4, 0, 0), bevel=.004)


@f_("monitor_cart", 1)
def monitor_cart(k, n):
    for x in (-1, 1):
        for z in (-1, 1):
            rod(k, (x * .20, .08, z * .17), (x * .20, .98, z * .17), .012, CHROME, 8)
            k.ball(.035, (x * .20, .035, z * .17), BLACK, 8)
    for y in (.22, .60, .97):
        k.box((.46, .018, .40), (0, y, 0), WHITE, bevel=.004)
    k.box((.36, .28, .20), (0, 1.125, 0), PLASTIC.of("d8dcd8"), bevel=.012)
    k.pane(.31, .20, (0, 1.145, .1008), "heart_monitor", shine=1.2)
    for i in range(6):
        k.cyl(.009, .008, (-.12 + i * .048, 1.015, .102), PLASTIC.of(["2a8a4a", "d8a01c", "b8281c", "2456a8", "888888", "888888"][i]), (90, 0, 0), sides=10, bevel=.002, fine=2)
        if i < 4:
            k.tube([(.18, 1.05 + i * .03, .02), (.26, .95, .06 + i * .02), (.25, .72, .10), (.10, .625, .06 + i * .03)], .003, PLASTIC.of(["2a8a4a", "d8a01c", "b8281c", "2456a8"][i]), 4, fine=0 if i % 2 == 0 else 1)
    k.box((.22, .10, .16), (-.06, .66, 0), PLASTIC.of("3a5a7a"), bevel=.01)
    k.box((.30, .14, .24), (0, .30, 0), CARD, bevel=.003)


@f_("crutches", 1)
def crutches(k, n):
    for s in (-1, 1):
        k.push((s * .12, 0, 0), (-7, 0, s * 4))
        for q in (-1, 1):
            k.tube([(q * .012, .30, 0), (q * .055, .70, 0), (q * .060, 1.24, 0)], .009, WOOD.of("c8a070"), 6)
        rod(k, (0, .02, 0), (0, .55, 0), .012, WOOD.of("c8a070"), 8)
        k.cyl(.020, .05, (0, .025, 0), RUBBER, sides=12)
        rod(k, (-.06, .88, 0), (.06, .88, 0), .017, FOAM.of("8a8a88"), 8)
        k.soft((.16, .05, .045), (0, 1.26, 0), FOAM.of("8a8a88"), puff=.3, round_=.45, n=6)
        k.pop()


# --------------------------------------------------------------------------------------------------------- the kitchen, bar
@f_("fryer", 1)
def fryer(k, n):
    k.box((.44, .78, .72), (0, .47, 0), STEEL, bevel=.006)
    for x in (-.18, .18):
        for z in (-.30, .30):
            rod(k, (x, 0, z), (x, .10, z), .02, STEEL, 8)
    k.box((.44, .26, .04), (0, 1.0, -.34), STEEL, bevel=.005)
    k.box((.36, .004, .44), (0, .862, .04), DARK, bevel=0)
    k.box((.35, .003, .43), (0, .866, .04), Mat("ceramic", "8a5a14"), bevel=0)
    k.box((.38, .44, .012), (0, .34, .364), STEEL.shade(1.1), bevel=.005)
    k.cyl(.028, .025, (.12, .66, .37), BLACK, (90, 0, 0), sides=16, fine=2)
    for s in (-1, 1):
        x = s * .09
        for y in (.80, .90):
            loop(k, [(x - .07, y, -.12), (x + .07, y, -.12), (x + .07, y, .18), (x - .07, y, .18)], .004, CHROME, 5)
        for i in range(10):
            z = -.12 + i * .0333
            rod(k, (x - .07, .90, z), (x - .07, .80, z), .0014, CHROME, 3, fine=1)
            rod(k, (x + .07, .90, z), (x + .07, .80, z), .0014, CHROME, 3, fine=1)
        k.tube([(x, .90, .18), (x, .97, .30), (x, .99, .46)], .009, CHROME, 8)
        rod(k, (x, .982, .36), (x, .992, .48), .014, BLACK, 8)
        for i in range(16 if s < 0 else 0):
            k.box((.008, .008, .06), (x + k.r.uniform(-.05, .05), .885 + k.r.uniform(0, .03), .03 + k.r.uniform(-.10, .10)), FOAM.of("e8b850"), (k.r.uniform(-20, 20), k.r.uniform(0, 180), 0), bevel=0, fine=0 if i % 2 else 2)


@f_("griddle", 1)
def griddle(k, n):
    k.box((.90, .22, .62), (0, .11, 0), STEEL, bevel=.006)
    k.box((.88, .025, .56), (0, .232, .0), CAST, bevel=.003)
    for x, z, w, d in ((0, -.30, .90, .02), (-.44, 0, .02, .60), (.44, 0, .02, .60)):
        k.box((w, .10, d), (x, .27, z), STEEL, bevel=.003)
    for i in range(3):
        k.cyl(.024, .025, (-.28 + i * .28, .12, .32), BLACK, (90, 0, 0), sides=14, fine=1)
    for i in range(5):
        k.lathe([(0, .245), (.052, .245), (.056, .255), (.050, .262), (0, .264)], (-.26 + i % 3 * .16, 0, -.10 + i // 3 * .17), Mat("leather", "5a3018"), sides=14)
    for i in range(3):
        k.lathe([(0, .2455), (.05, .2455), (.045, .248), (0, .2485)], (.28, 0, -.16 + i * .14), Mat("ceramic", "f4f0e4"), sides=12, squash=(1, 1.15))
        k.ball(.018, (.28, .250, -.16 + i * .14), Mat("ceramic", "f0a01c"), 10, squash=(1, .5, 1))
    k.box((.09, .002, .10), (.08, .247, .16), CHROME, bevel=0)
    k.tube([(.08, .248, .20), (.08, .30, .28), (.08, .31, .42)], .007, CHROME, 6)


@f_("prep_table", 1)
def prep_table(k, n):
    k.box((1.5, .035, .70), (0, .885, 0), STEEL, bevel=.006)
    k.box((1.5, .10, .02), (0, .95, -.34), STEEL, bevel=.003)
    k.box((1.42, .02, .62), (0, .28, 0), STEEL, bevel=.003)
    for x in (-.69, .69):
        for z in (-.29, .29):
            rod(k, (x, 0, z), (x, .87, z), .021, STEEL, 10)
    k.box((.50, .022, .34), (-.30, .914, .05), PLASTIC.of("e8ece4"), bevel=.004)
    k.push((-.16, .928, .05), (0, 25, 0))
    k.cut([(0, -.022), (.18, -.018), (.21, .02), (0, .02)], .0022, (0, .001, 0), CHROME, (-90, 0, 0))
    k.box((.11, .018, .024), (-.055, .006, 0), BLACK, bevel=.004)
    k.pop()
    for i in range(9):
        k.cyl(.020, .004, (-.44 + i % 5 * .036, .927 + i // 5 * .003, .04 + i // 5 * .04), Mat("ceramic", "4a9a3a"), (k.r.uniform(-8, 8), 0, 0), sides=10, bevel=0, fine=0 if i % 2 else 2)
    for i in range(3):
        k.box((.17, .10, .28), (.25 + i * .19, .955, -.05), STEEL, bevel=.008)
        k.box((.15, .004, .26), (.25 + i * .19, 1.004, -.05), Mat("leather", ["8ab04a", "c83a2a", "e8d8a0"][i]), bevel=0)
    for i in range(3):
        k.lathe([(0, .29), (.11, .29), (.13, .30), (.13, .48), (.126, .48), (.124, .30)], (-.45 + i * .34, 0, 0), STEEL.shade(1.1), sides=22)


@f_("dish_pit", 1)
def dish_pit(k, n):
    k.box((1.6, .03, .68), (0, .885, 0), STEEL, bevel=.005) if k.lod == 2 else None
    for x, w in ((-.66, .28), (.66, .28), (0, .06)):
        k.box((w, .03, .68), (x, .885, 0), STEEL, bevel=.004, fine=0)
    for z in (-.30, .30):
        k.box((1.04, .03, .08), (0, .885, z), STEEL, bevel=.004)
    for s in (-1, 1):
        for a, b in (((.46, .30, .012), (s * .275, .74, -.255)), ((.46, .30, .012), (s * .275, .74, .255)), ((.012, .30, .52), (s * .045, .74, 0)), ((.012, .30, .52), (s * .505, .74, 0)), ((.46, .012, .52), (s * .275, .59, 0))):
            k.box(a, b, STEEL.shade(.85), bevel=0)
    k.box((.44, .004, .50), (-.275, .80, 0), Mat("chrome", "8ab0b8"), bevel=0)
    for i in range(14):
        k.ball(k.r.uniform(.02, .05), (-.275 + k.r.uniform(-.18, .18), .802, k.r.uniform(-.2, .2)), CERAMIC, 7, squash=(1, .45, 1), fine=0 if i % 2 else 2)
    k.box((1.6, .22, .02), (0, .99, -.335), STEEL, bevel=.003)
    for x in (-.75, .75):
        for z in (-.29, .29):
            rod(k, (x, 0, z), (x, .87, z), .021, STEEL, 10)
    k.tube([(0, 1.0, -.31), (0, 1.12, -.30), (0, 1.16, -.20), (0, 1.13, -.06)], .013, CHROME, 8)
    pts = []
    for i in range(70 if k.lod == 0 else 24):
        t = i / (69 if k.lod == 0 else 23)
        a = t * TAU * 11
        pts.append((.30 + math.cos(a) * .022, 1.10 + t * .62, -.28 + math.sin(a) * .022))
    k.tube(pts, .0035, CHROME, 4)
    k.tube([(.30, 1.0, -.28), (.30, 1.74, -.28), (.30, 1.84, -.20), (.30, 1.78, -.08), (.30, 1.45, -.05)], .009, RUBBER, 7)
    k.cyl(.026, .06, (.30, 1.42, -.05), CHROME, sides=14)
    for i in range(6):
        k.lathe([(0, 0), (.08, .002), (.125, .016), (.12, .018), (.07, .006)], (.66, .902 + i * .010, 0), CERAMIC, sides=22, fine=0 if i in (0, 5) else 2)


@f_("ice_machine", 1)
def ice_machine(k, n):
    k.box((.76, .80, .72), (0, .46, 0), STEEL, bevel=.008)
    k.box((.76, .62, .66), (0, 1.18, -.03), STEEL.shade(.9), bevel=.008)
    for x in (-.32, .32):
        for z in (-.30, .30):
            k.cyl(.022, .07, (x, .035, z), BLACK, sides=8)
    k.push((0, .72, .36), (-14, 0, 0))
    k.box((.68, .28, .03), (0, 0, 0), PLASTIC.of("2a2e34"), bevel=.008)
    k.box((.50, .03, .03), (0, -.12, .02), PLASTIC.of("3a4048"), bevel=.006)
    k.pop()
    for i in range(10):
        k.box((.56, .012, .008), (0, .98 + i * .024, .302), DARK, bevel=0, fine=1)
    k.text("POLAR JACK", .055, (0, 1.38, .302), PAINT.of("2a6aa8"), font=HEAVY, depth=0, fine=2)


@f_("soda_fountain", 1)
def soda_fountain(k, n):
    k.box((.76, .10, .60), (0, .05, 0), STEEL, bevel=.006)
    k.box((.68, .008, .26), (0, .104, .14), DARK, bevel=0)
    for i in range(17):
        k.box((.008, .010, .26), (-.32 + i * .04, .108, .14), STEEL, bevel=0, fine=1)
    k.box((.76, .52, .28), (0, .36, -.15), BLACK, bevel=.010)
    k.box((.76, .24, .50), (0, .74, -.04), STEEL, bevel=.012)
    k.box((.72, .20, .006), (0, .74, .212), glow("e8f4ff", .8), bevel=0)
    k.text("FOUNTAIN", .085, (0, .74, .216), PAINT.of("b8281c"), font=HEAVY, depth=0, fine=2)
    for i in range(6):
        x = -.30 + i * .12
        k.box((.075, .11, .07), (x, .55, .03), PLASTIC.of(["b8281c", "e8781c", "3a9a4a", "6a3a1c", "e8c01c", "2a6ac8"][i]), bevel=.008)
        k.cyl(.014, .05, (x, .475, .03), BLACK, sides=10)
        k.box((.028, .07, .010), (x, .46, .055), CHROME, (-16, 0, 0), bevel=.003, fine=2)


@f_("beer_taps", 2)
def beer_taps(k, n):
    """A T tower of six, a row on a pipe of ten."""
    w, m = ((.62, 6), (1.3, 10))[n]
    if n == 0:
        k.lathe([(0, 0), (.09, 0), (.09, .012), (.045, .03), (.040, .34)], (0, 0, 0), BRASS, sides=22)
    else:
        for s in (-1, 1):
            k.lathe([(0, 0), (.06, 0), (.06, .012), (.030, .02), (.030, .34)], (s * w * .36, 0, 0), BRASS, sides=18)
    k.push((0, .36, 0), (0, 0, 90))
    k.lathe([(0, -w / 2 - .03), (.03, -w / 2 - .025), (.042, -w / 2), (.042, w / 2), (.03, w / 2 + .025), (0, w / 2 + .03)], (0, 0, 0), BRASS, sides=20)
    k.pop()
    for i in range(m):
        x = (i - (m - 1) / 2) * w / m
        k.tube([(x, .36, .04), (x, .36, .085), (x, .30, .105)], [.012, .013, .009], CHROME, 8)
        c = ["b8281c", "2a6a4a", "e0a81c", "1a1c1e", "2456a8"][i % 5]
        k.push((x, .39, .075), (-6, 0, 0))
        k.lathe([(.010, 0), (.011, .02), (.017, .10), (.022, .17), (.012, .195), (0, .20)], (0, 0, 0), PAINT.of(c), sides=12, squash=(1, .7))
        k.cyl(.014, .002, (0, .14, .0148), BRASS, (90, 0, 0), sides=12, bevel=0, fine=2)
        k.pop()
    k.box((w + .06, .012, .14), (0, .006, .16), STEEL, bevel=.003)
    for i in range(int(w / .03)):
        k.box((.010, .004, .12), (-w / 2 + .015 + i * .03, .013, .16), DARK, bevel=0, fine=1)


@f_("napkin_holder", 2)
def napkin_holder(k, n):
    """Chrome box; the diner's set: ketchup, mustard, salt, pepper, sugar."""
    k.box((.11, .16, .12), (0, .08, 0), CHROME, bevel=.008)
    for s in (-1, 1):
        k.box((.075, .11, .006), (0, .085, s * .0585), DARK, bevel=0)
        k.box((.07, .10, .006), (0, .083, s * .0610), PAPER, (s * 4, 0, 0), bevel=0)
    if n == 0:
        return
    for x, c in ((.10, "b8281c"), (.165, "e8b81c")):
        k.lathe([(0, 0), (.027, 0), (.029, .01), (.029, .13), (.018, .155), (.005, .19), (0, .19)], (x, 0, 0), PLASTIC.of(c), sides=16)
    for x, z, c in ((-.10, .03, "e8e8e4"), (-.10, -.03, "2a2a2c")):
        k.lathe([(0, 0), (.018, 0), (.020, .06), (.016, .07)], (x, 0, z), Mat("ceramic", c), sides=8, angle=10)
        k.lathe([(.017, .07), (.017, .082), (.008, .092), (0, .093)], (x, 0, z), CHROME, sides=14)
    k.lathe([(0, 0), (.032, 0), (.034, .01), (.034, .12), (.028, .13)], (-.165, 0, 0), Mat("ceramic", "f0f0f0"), sides=14)
    k.lathe([(.029, .13), (.029, .145), (.010, .152), (0, .152)], (-.165, 0, 0), CHROME, sides=14)


@f_("menu_board", 2)
def menu_board(k, n):
    """Lit panels, chalk. Hangs."""
    if n == 0:
        for i in range(3):
            k.box((.78, .56, .07), ((i - 1) * .80, 0, .035), BLACK, bevel=.005)
            k.pane(.74, .52, ((i - 1) * .80, 0, .0708), ["menu_lit", "food_pizza", "menu"][i], shine=1.0)
    else:
        for s in (-1, 1):
            k.box((1.0, .05, .03), (0, s * .37, .015), WOOD.of("8a5a30"), bevel=.005)
            k.box((.05, .78, .03), (s * .52, 0, .015), WOOD.of("8a5a30"), bevel=.005)
        k.box((1.0, .70, .01), (0, 0, .008), DARK, bevel=0)
        k.pane(.48, .66, (-.25, 0, .0135), "chalk_coffee")
        k.pane(.48, .66, (.25, 0, .0135), "chalk_soup")


# ----------------------------------------------------------------------------------------------------------------- the shop
@f_("mannequin", 4)
def mannequin(k, n):
    """Him, her, a bust on a pole, a coat on a bust. No face, the head's an egg."""
    m = PLASTIC.of(["d8d0c4", "e8e4dc", "c8a880", "c8a880"][n])
    g = .88 if n == 1 else 1
    top = 1.46 if n < 2 else 1.42
    body = [(.86, .165, .115), (.98, .150 * (1.04 if n == 1 else 1), .110), (1.10, .130 * (.84 if n == 1 else 1), .095), (1.26, .165 * g, .115), (1.38, .180 * g, .100), (top, .085, .070), (1.50, .050, .052), (1.56, .046, .050)]
    k.loft([[(math.cos(a) * w, y, math.sin(a) * d) for a in [TAU * i / 20 for i in range(20)]][::-1] for y, w, d in body], m)
    if n < 2:
        k.ball(.092, (0, 1.68, .01), m, 18, squash=(.84, 1.28, 1))
        for s in (-1, 1):
            k.tube([(s * .085, .90, 0), (s * .092, .50, .01), (s * .095, .10, -.01)], [.085, .056, .038], m, 12)
            k.soft((.08, .07, .22), (s * .095, .055, .045), m, puff=.3, round_=.45, n=6)
            b = .10 if s > 0 and n == 1 else 0
            k.tube([(s * .175 * g, 1.38, 0), (s * (.225 + b), 1.13, -.02), (s * (.225 - b), .90 + b, .06)], [.048, .036, .026], m, 10)
            k.soft((.05, .13, .035), (s * (.222 - b), .84 + b, .075), m, puff=.3, round_=.45, n=6)
        k.lathe([(0, 0), (.20, 0), (.20, .008), (0, .010)], (0, 0, 0), CHROME, sides=28)
        rod(k, (0, 0, -.06), (0, .86, -.06), .009, CHROME, 8)
    else:
        k.lathe([(.047, 1.555), (.050, 1.565), (.020, 1.59), (.015, 1.63), (0, 1.64)], (0, 0, 0), WOOD.of("5a3a20"), sides=16)
        rod(k, (0, .20, 0), (0, .87, 0), .016, WOOD.of("5a3a20"), 10)
        for i in range(3):
            a = TAU * i / 3 + .5
            k.tube([(0, .28, 0), (math.cos(a) * .12, .22, math.sin(a) * .12), (math.cos(a) * .24, .015, math.sin(a) * .24)], .014, WOOD.of("5a3a20"), 8)
    if n in (0, 3):
        c = FABRIC.of("3a4a3a") if n == 0 else FABRIC.of("6a2a2a")
        k.loft([[(math.cos(a) * w, y, math.sin(a) * d) for a in [TAU * i / 22 for i in range(22)]][::-1] for y, w, d in ((.72, .215, .160), (.95, .185, .140), (1.12, .165, .125), (1.28, .192, .138), (1.40, .200, .118), (1.475, .095, .082))], c)
        for s in (-1, 1):
            k.tube([(s * .175, 1.38, 0), (s * .235, 1.13, -.02), (s * .235, .93, .05)], [.066, .056, .048], c.shade(.94), 12)
            k.tube([(s * .035, 1.47, .085), (s * .055, 1.40, .128), (s * .02, 1.20, .137)], [.012, .024, .008], c.shade(1.2), 6, flat=.35)
        for i in range(4):
            k.cyl(.009, .004, (.012, 1.15 - i * .10, .134 + i * .009), BRASS, (90, 0, 0), sides=10, fine=2)
    elif n == 1:
        c = FABRIC.of("a83a5a")
        k.loft([[(math.cos(a) * w * (1 + .05 * math.sin(a * 9) * q), y, math.sin(a) * d * (1 + .05 * math.sin(a * 9) * q)) for a in [TAU * i / 36 for i in range(36)]][::-1] for y, w, d, q in ((.48, .29, .25, 1), (.80, .20, .165, .6), (.98, .165, .125, .2), (1.10, .120, .105, 0), (1.26, .155, .126, 0), (1.40, .150, .105, 0))], c)


@f_("taxidermy", 2)
def taxidermy(k, n):
    """A salmon on a plaque, a buck. Hang."""
    if n == 0:
        flat_ = [(math.cos(a) * .46 * (1 + .04 * math.cos(a * 4)), math.sin(a) * .17) for a in [TAU * i / 26 for i in range(26)]]
        k.cut(flat_, .025, (0, 0, .0125), WOOD.of("5a3018"), bevel=.006)
        k.push((0, .01, .075))
        o = [(-.36, .012, .010), (-.26, .045, .022), (-.05, .085, .045), (.15, .078, .042), (.28, .050, .034), (.35, .015, .012)]
        ring_ = lambda f0, f1: [[(x, math.sin(a) * h, math.cos(a) * d) for a in [f0 + (f1 - f0) * j / 10 for j in range(11)]] for x, h, d in o]
        k.loft(ring_(-.1, math.pi + .1), Mat("chrome", "5a6a7a"))
        k.loft(ring_(math.pi, TAU), Mat("chrome", "c8c0b8"))
        k.cut([(-.34, 0), (-.47, .11), (-.43, 0), (-.47, -.11)], .010, (0, 0, 0), Mat("chrome", "4a5a6a"))
        k.cut([(-.06, .07), (.02, .15), (.08, .078)], .008, (0, 0, 0), Mat("chrome", "4a5a6a"))
        k.cut([(.10, -.06), (.03, -.13), (.05, -.07)], .008, (0, 0, .02), Mat("chrome", "8a8a88"))
        k.ball(.009, (.295, .014, .030), DARK, 8)
        for i in range(22):
            k.ball(.004, (k.r.uniform(-.25, .22), k.r.uniform(.02, .06), .040), DARK, 5, squash=(1, 1, .3), fine=1)
        k.pop()
        k.box((.12, .035, .003), (0, -.125, .027), BRASS, bevel=.001)
        k.text("38 LB", .018, (0, -.125, .0292), BLACK, font=HEAVY, depth=0, fine=1)
        return
    m = Mat("carpet", "8a6440")
    k.cut([(-.15, .14), (.15, .14), (.17, -.02), (0, -.26), (-.17, -.02)], .025, (0, 0, .0125), WOOD.of("3a2010"), bevel=.008)
    k.loft([[(math.cos(a) * w, y + math.sin(a) * h, z) for a in [TAU * i / 18 for i in range(18)]] for z, y, w, h in ((.02, -.06, .12, .16), (.14, .01, .09, .12), (.24, .12, .075, .09), (.31, .17, .072, .075), (.40, .15, .052, .055), (.49, .11, .036, .036), (.53, .10, .025, .026))], m)
    k.ball(.022, (0, .108, .532), DARK, 10, squash=(1.1, .8, .5))
    for s in (-1, 1):
        k.ball(.013, (s * .060, .185, .355), DARK, 10)
        k.push((s * .075, .225, .27), (10, s * 30, s * -62))
        k.loft([[(math.cos(a) * w, y, math.sin(a) * .012) for a in [TAU * i / 10 for i in range(10)]][::-1] for y, w in ((0, .012), (.05, .032), (.11, .024), (.15, .003))], m)
        k.pop()
        a = Mat("stone", "a08a68")
        k.tube([(s * .035, .235, .29), (s * .12, .36, .22), (s * .24, .48, .22), (s * .27, .62, .32)], [.017, .015, .012, .004], a, 8)
        for p, q in (((s * .09, .32, .24), (s * .06, .44, .34)), ((s * .17, .42, .215), (s * .15, .58, .27)), ((s * .235, .475, .22), (s * .22, .63, .24))):
            rod(k, p, q, .011, a, 6, .003)


@f_("gun_rack", 1)
def gun_rack(k, n):
    """Empty; the guns go in by themselves. Hangs."""
    k.box((1.10, .90, .02), (0, 0, .01), WOOD.of("4a2a18"), bevel=.005)
    for y in (-.32, .28):
        k.box((1.10, .09, .09), (0, y, .06), WOOD.of("5a3420"), bevel=.006)
        for i in range(7):
            k.box((.055, .092, .07), (-.45 + i * .15, y, .076), FELT.shade(.7), bevel=.004)
    k.tube([(-.54, -.02, .11), (.54, -.02, .11)], .008, STEEL, 8)
    k.box((.04, .06, .025), (.50, -.05, .115), BRASS, bevel=.004)


@f_("vest_stand", 2)
def vest_stand(k, n):
    """A plate carrier, a soft vest, each on its stand."""
    k.lathe([(0, 0), (.18, 0), (.18, .012), (.02, .02)], (0, 0, 0), CAST, sides=22)
    rod(k, (0, .01, 0), (0, 1.42, 0), .016, CAST, 10)
    k.tube([(-.21, 1.36, 0), (-.08, 1.43, 0), (.08, 1.43, 0), (.21, 1.36, 0)], .020, WOOD.of("6a4a2a"), 8)
    c = FABRIC.of("5a5a40" if n == 0 else "1a1e2a")
    for s in (-1, 1):
        k.soft((.31, .40, .055), (0, 1.13, s * .115), c, puff=.18, round_=.12, n=8)
        k.tube([(s * .10, 1.31, -.115), (s * .115, 1.425, 0), (s * .10, 1.31, .115)], .030, c.shade(.9), 8, flat=.35)
        k.soft((.05, .20, .24), (s * .165, 1.03, 0), c.shade(.9), puff=.15, round_=.2, n=6)
    if n == 0:
        for i in range(5):
            k.box((.27, .018, .006), (0, 1.27 - i * .042, .146), c.shade(.75), bevel=.001, fine=1)
        for i in range(3):
            k.soft((.080, .15, .035), (-.09 + i * .09, 1.02, .160), c.shade(1.1), puff=.15, round_=.15, n=6)
            k.box((.072, .05, .012), (-.09 + i * .09, 1.075, .180), c.shade(.85), bevel=.004, fine=2)
        k.box((.10, .05, .004), (0, 1.25, .150), BLACK, bevel=.001)
    else:
        k.box((.20, .06, .004), (0, 1.23, .146), PAINT.of("d8d8d0"), bevel=.001)
        k.text("SECURITY", .030, (0, 1.23, .1485), BLACK, font=HEAVY, depth=0, fine=2)


@f_("target_stand", 2)
def target_stand(k, n):
    """Paper, steel."""
    if n == 0:
        for s in (-1, 1):
            k.box((.04, 1.75, .02), (s * .24, .875, 0), RAW, bevel=.002)
            k.box((.05, .05, .50), (s * .24, .025, 0), RAW, bevel=.003)
        k.box((.50, .04, .04), (0, .04, 0), RAW, bevel=.003)
        k.box((.46, .74, .006), (0, 1.36, .012), CARD, bevel=0)
        k.pane(.44, .70, (0, 1.36, .0158), "target")
        for i in range(9):
            k.cyl(.0055, .001, (k.r.gauss(.01, .05), 1.38 + k.r.gauss(0, .08), .0165), DARK, (90, 0, 0), sides=7, bevel=0, fine=1)
    else:
        rod(k, (0, .1, 0), (0, 1.25, 0), .025, RUST, 8)
        for a in (0, 120, 240):
            rod(k, (0, .28, 0), (math.sin(math.radians(a)) * .34, .01, math.cos(math.radians(a)) * .34), .016, RUST, 6)
        k.cyl(.15, .012, (0, 1.38, .03), WHITE, (90, 0, 0), sides=26)
        for i in range(12):
            k.cyl(k.r.uniform(.008, .016), .001, (k.r.gauss(0, .05), 1.38 + k.r.gauss(0, .05), .0367), STEEL, (90, 0, 0), sides=8, bevel=0, fine=1)


# ----------------------------------------------------------------------------------------------------------------- the band
@f_("drum_kit", 1)
def drum_kit(k, n):
    c = Mat("ceramic", "8a1a2a")

    def drum(at, r, h, turn=(0, 0, 0)):
        k.push(at, turn)
        k.cyl(r, h, (0, 0, 0), c, sides=26, bevel=0)
        for s in (-1, 1):
            k.lathe([(r + .002, s * h / 2 - .012), (r + .009, s * h / 2 - .008), (r + .009, s * h / 2 + .008), (r + .002, s * h / 2 + .010)], (0, 0, 0), CHROME, sides=26)
            k.cyl(r - .003, .003, (0, s * (h / 2 + .002), 0), WHITE, sides=26, bevel=0)
        for i in range(8):
            a = TAU * i / 8
            rod(k, (math.cos(a) * (r + .010), -h * .42, math.sin(a) * (r + .010)), (math.cos(a) * (r + .010), h * .42, math.sin(a) * (r + .010)), .005, CHROME, 5, fine=1)
        k.pop()

    def cymbal(at, r, foot, tilt=8):
        k.push(at, (tilt, 0, tilt * .5))
        k.lathe([(r, 0), (r * .3, .020), (r * .18, .036), (0, .040)], (0, 0, 0), BRASS, sides=30)
        k.lathe([(0, .036), (r * .18, .032), (r * .3, .016), (r, -.002)], (0, 0, 0), BRASS, sides=30)
        k.pop()
        rod(k, (at[0], .12, at[2]), (at[0], at[1] + .05, at[2]), .010, CHROME, 8)
        for i in range(3):
            a = TAU * i / 3 + foot
            rod(k, (at[0], .30, at[2]), (at[0] + math.cos(a) * .22, .01, at[2] + math.sin(a) * .22), .008, CHROME, 6)
    drum((0, .28, .05), .28, .42, (90, 0, 0))
    k.text("MOLD", .15, (0, .28, .2645), BLACK, font=HEAVY, depth=0, fine=2)
    for s in (-1, 1):
        rod(k, (s * .22, .14, .18), (s * .32, .01, .28), .010, CHROME, 6)
        drum((s * .17, .70, .02), .14, .20, (-16, 0, s * -5))
        rod(k, (s * .06, .54, .02), (s * .14, .66, .02), .012, CHROME, 6)
    drum((.52, .32, -.30), .20, .38)
    drum((-.42, .60, -.30), .175, .13, (4, 0, 0))
    for i in range(3):
        a = TAU * i / 3
        rod(k, (-.42, .50, -.30), (-.42 + math.cos(a) * .20, .01, -.30 + math.sin(a) * .20), .009, CHROME, 6)
        rod(k, (.52 + math.cos(a) * .21, .0, -.30 + math.sin(a) * .21), (.52 + math.cos(a) * .21, .35, -.30 + math.sin(a) * .21), .009, CHROME, 6)
    cymbal((-.68, 1.08, .05), .22, .3)
    cymbal((.62, 1.18, .10), .25, 1.2, 12)
    cymbal((-.74, .84, -.34), .175, .8, 0)
    k.lathe([(.175, .0), (.05, -.020), (0, -.024)][::-1], (-.74, .835, -.34), BRASS, sides=26)
    k.cyl(.17, .08, (0, .50, -.72), Mat("vinyl", "1a1a1c"), sides=24, bevel=.02)
    rod(k, (0, .1, -.72), (0, .46, -.72), .018, CHROME, 8)
    for i in range(3):
        a = TAU * i / 3
        rod(k, (0, .22, -.72), (math.cos(a) * .22, .01, -.72 + math.sin(a) * .22), .010, CHROME, 6)
    for s in (0, 1):
        rod(k, (-.50 + s * .04, .678, -.42), (-.28 - s * .03, .682, -.16), .007, WOOD.of("d8b078"), 6, .004)


@f_("amp", 2)
def amp(k, n):
    """A combo, a stack."""
    def cab(y, w, h, d, cones):
        k.box((w, h, d), (0, y + h / 2, 0), Mat("vinyl", "1a1a1c"), bevel=.012)
        k.box((w - .06, h - .06, .008), (0, y + h / 2, d / 2 + .001), FABRIC.of("3a3632"), bevel=0)
        for x, q in cones:
            k.lathe([(.125, 0), (.118, .004), (.04, .001), (0, .004)], (x, y + q, d / 2 + .0055), Mat("fabric", "26231f"), (90, 0, 0), 22, fine=1)
        for sx in (-1, 1):
            for sy in (0, 1):
                k.box((.035, .035, .035), (sx * (w / 2 - .014), y + .014 + sy * (h - .028), d / 2 - .012), CHROME if n == 0 else BLACK, bevel=.008, fine=2)

    def head(y, w, d):
        k.box((w - .06, .055, .010), (0, y, d / 2 + .004), BRASS if n else CHROME, bevel=.002)
        for i in range(8):
            k.cyl(.012, .016, (-w * .36 + i * .055, y, d / 2 + .016), BLACK, (90, 0, 0), sides=12, bevel=.002, fine=1)
        k.cyl(.006, .006, (w * .38, y, d / 2 + .012), glow("ff3020", 1.6), (90, 0, 0), sides=8, bevel=0)
    if n == 0:
        cab(.02, .58, .44, .26, [(0, .20)])
        head(.425, .58, .26)
        k.tube([(-.12, .46, 0), (-.10, .49, 0), (.10, .49, 0), (.12, .46, 0)], .011, RUBBER, 6)
    else:
        for y in (.03, .76):
            cab(y, .74, .72, .35, [(-.17, .20), (.17, .20), (-.17, .52), (.17, .52)])
        k.box((.74, .27, .26), (0, 1.62, -.03), Mat("vinyl", "1a1a1c"), bevel=.012)
        head(1.57, .74, .20)
        k.text("GANNET", .07, (0, 1.67, .1012), WHITE, font=HEAVY, depth=.001, fine=2)
        k.tube([(-.30, 1.57, .12), (-.42, 1.2, .26), (-.45, .3, .34), (-.55, .008, .50), (-.2, .008, .62)], .004, RUBBER, 5)


@f_("piano", 1)
def piano(k, n):
    m = Mat("ceramic", "2a1610")
    k.box((1.48, 1.18, .28), (0, .60, -.17), m, bevel=.008)
    k.box((1.52, .035, .34), (0, 1.205, -.16), m, bevel=.008)
    k.box((1.48, .10, .34), (0, .62, .12), m, bevel=.008)
    for s in (-1, 1):
        k.box((.06, .22, .32), (s * .71, .70, .12), m, bevel=.010)
        k.lathe([(.028, .06), (.035, .10), (.022, .20), (.030, .45), (.038, .57)], (s * .68, 0, .24), m, sides=14)
        k.box((.09, .06, .62), (s * .69, .03, -.01), m, bevel=.008)
    if k.lod < 2:
        for i in range(52):
            k.box((.0245, .020, .145), (-.65 + i * .0255, .685, .20), Mat("ceramic", "f0ece0"), bevel=0)
            if i % 7 not in (2, 6) and i < 51:
                k.box((.012, .018, .09), (-.637 + i * .0255, .700, .17), BLACK, bevel=0, fine=0)
    else:
        k.box((1.32, .02, .145), (0, .685, .20), Mat("ceramic", "f0ece0"), bevel=0)
    k.push((0, .94, -.015), (-10, 0, 0))
    k.box((.66, .24, .014), (0, 0, 0), m.shade(1.3), bevel=.004)
    for s in (-1, 1):
        k.box((.20, .26, .003), (s * .102, .03, .012), PAPER, (0, s * 3, 0), bevel=0)
        for i in range(6):
            k.box((.16, .010, .0008), (s * .102, .12 - i * .036, .0142), DARK, (0, s * 3, 0), bevel=0, fine=1)
    k.pop()
    for i in range(3):
        k.box((.025, .012, .09), (-.07 + i * .07, .05, .02), BRASS, bevel=.004)


# ------------------------------------------------------------------------------------------------------------- the office
@f_("lockers", 3)
def lockers(k, n):
    """Shut, one open, dented and tagged."""
    c = PAINT.of(["5a7a8a", "3a5a4a", "8a6a3a"][n])
    k.box((.96, 1.72, .42), (0, .94, -.01), c.shade(.6), bevel=.003)
    k.box((.96, .08, .40), (0, .04, 0), DARK, bevel=0)
    for i in range(3):
        x = -.32 + i * .32
        turn = 105 if n == 1 and i == 1 else (6 if n == 2 and i == 0 else 0)
        k.push((x - .15, .94, .205), (0, -turn, 0))
        k.box((.305, 1.68, .016), (.1525, 0, 0), c, bevel=.003)
        for s in (-1, 1):
            for j in range(5):
                k.box((.15, .010, .006), (.1525, s * .70 + j * .024 - .048, .010), DARK, bevel=0, fine=1)
        k.box((.03, .11, .016), (.265, 0, .014), CHROME, bevel=.004)
        k.cyl(.020, .014, (.265, -.10, .018), BLACK, (90, 0, 0), sides=14, fine=2)
        k.box((.06, .03, .002), (.1525, .58, .0095), WHITE, bevel=0, fine=2)
        k.text(str(114 + i + n * 10), .022, (.1525, .58, .0107), BLACK, font=HEAVY, depth=0, fine=1)
        k.pop()
    if n == 1:
        k.box((.29, 1.62, .005), (0, .94, .2015), DARK, bevel=0)
        k.box((.28, .012, .02), (0, 1.52, .21), c, bevel=0)
        k.loft([[(math.cos(a) * w, y, .235 + math.sin(a) * .03) for a in [TAU * i / 12 for i in range(12)]][::-1] for y, w in ((.75, .12), (1.2, .11), (1.40, .10), (1.46, .02))], FABRIC.of("2a3a5a"))
    if n == 2:
        k.pane(.60, .45, (.08, .85, .2152), "tag_1", (0, 0, 8))


@f_("server_rack", 1)
def server_rack(k, n):
    k.box((.60, 2.0, .90), (0, 1.0, -.02), BLACK, bevel=.006)
    k.box((.50, 1.88, .006), (0, 1.0, .433), DARK, bevel=0)
    r = k.r
    y = .10
    i = 0
    while y < 1.86:
        h = r.choice((.042, .042, .086, .13))
        if i % 6 != 5:
            k.box((.48, h - .004, .03), (0, y + h / 2, .445), STEEL.shade(.35 + .3 * (i % 2)), bevel=.002)
            for j in range(3 if h < .1 else 6):
                k.box((.006, .006, .002), (-.21 + j * .016, y + h / 2, .4615), glow(r.choice(["40ff80", "40ff80", "40b0ff", "ffa030"]), 2.2), bevel=0, fine=0 if j == 0 else 1)
            for j in range(8):
                k.box((.034, h * .55, .003), (-.10 + j * .042, y + h / 2, .4615), DARK, bevel=0, fine=1)
        y += h
        i += 1
    for j in range(7):
        a, b = r.uniform(.3, 1.7), r.uniform(.3, 1.7)
        k.tube([(.22, a, .46), (.27, a, .50), (.275, (a + b) / 2, .51), (.27, b, .50), (.22, b, .46)], .004, PLASTIC.of(["2456a8", "e8c01c", "b8281c"][j % 3]), 5, fine=0 if j % 2 == 0 else 1)


@f_("water_cooler", 1)
def water_cooler(k, n):
    k.box((.32, .98, .32), (0, .49, 0), PLASTIC.of("e4e4e0"), bevel=.02)
    k.box((.26, .22, .03), (0, .76, .150), DARK, bevel=.01)
    for s, c in ((-1, "2a6ac8"), (1, "b8281c")):
        k.box((.030, .045, .045), (s * .055, .82, .175), PLASTIC.of(c), bevel=.005)
    k.box((.20, .015, .10), (0, .665, .175), STEEL, bevel=.003)
    k.lathe([(.05, .97), (.06, 1.02), (.135, 1.07), (.138, 1.38), (.12, 1.41), (0, 1.42)], (0, 0, 0), Mat("chrome", "7ab8e0", glass=True), sides=26)
    for y in (1.14, 1.22, 1.30):
        k.lathe([(.138, y - .010), (.132, y), (.138, y + .010)], (0, 0, 0), Mat("chrome", "5a98c8", glass=True), sides=26, fine=2)
    k.cyl(.036, .30, (.195, .72, .05), Mat("chrome", "d8e4e8", glass=True), sides=14)
    for i in range(6):
        k.lathe([(.022, 0), (.033, .05), (.031, .05)], (.195, .60 + i * .035, .05), PAPER, sides=12, fine=1)


@f_("whiteboard", 2)
def whiteboard(k, n):
    """Clean enough; a case somebody is losing sleep over. Hangs."""
    w, h = 1.5, .95
    k.box((w, h, .015), (0, 0, .008), CERAMIC, bevel=0)
    for s in (-1, 1):
        k.box((w + .04, .025, .024), (0, s * h / 2, .012), STEEL, bevel=.003)
        k.box((.025, h, .024), (s * w / 2, 0, .012), STEEL, bevel=.003)
    k.box((w * .7, .012, .06), (0, -h / 2 - .01, .045), STEEL, bevel=.002)
    for i, c in enumerate(("1a1a1c", "b8281c", "2456a8")):
        rod(k, (-.3 + i * .16, -h / 2 + .005, .05), (-.18 + i * .16, -h / 2 + .005, .05), .008, PLASTIC.of(c), 8)
    scr = "C:/Windows/Fonts/segoeprb.ttf"
    if n == 0:
        for i, t in enumerate(("Q3: LESS WATER DAMAGE", "1. fix roof", "2. fix roof", "3. who has the van?")):
            k.text(t, .068 if i == 0 else .062, (0, .33 - i * .17, .0165), PAINT.of(["b8281c", "1a1a1c", "1a1a1c", "2456a8"][i]), font=scr, depth=0, fine=2)
    else:
        pins = [(-.52, .25), (-.10, .32), (.38, .22), (-.35, -.18), (.12, -.14), (.55, -.24)]
        for i, (x, y) in enumerate(pins):
            k.pane(.17, .21, (x, y, .0168), ["photo", "wanted", "news_1", "id_license", "map", "photo"][i], (0, 0, k.r.uniform(-7, 7)))
            k.cyl(.006, .008, (x, y + .09, .020), PAINT.of("d8281c"), (90, 0, 0), sides=10, fine=2)
        for a, b in ((0, 1), (1, 2), (0, 3), (1, 4), (4, 5), (2, 5)):
            rod(k, (pins[a][0], pins[a][1] + .09, .024), (pins[b][0], pins[b][1] + .09, .024), .0016, PAINT.of("d8281c"), 4)
        k.text("WHO?", .10, (.50, .02, .0165), PAINT.of("b8281c"), (0, 0, 6), font=scr, depth=0, fine=2)


@f_("fire_extinguisher", 1)
def fire_extinguisher(k, n):
    """Hangs, a meter up."""
    k.push((0, -.20, .085))
    k.lathe([(0, 0), (.065, 0), (.070, .010), (.070, .34), (.055, .385), (.022, .405), (.022, .42)], (0, 0, 0), Mat("ceramic", "b81a14"), sides=24)
    k.cyl(.022, .035, (0, .43, 0), CHROME, sides=12)
    k.box((.022, .012, .13), (0, .455, .035), BLACK, (-9, 0, 0), bevel=.003)
    k.box((.022, .012, .11), (0, .478, .030), BLACK, (9, 0, 0), bevel=.003)
    k.cyl(.014, .010, (.028, .43, .010), WHITE, (90, 0, 0), sides=12, fine=2)
    k.tube([(-.02, .43, 0), (-.08, .42, .01), (-.088, .30, .02), (-.080, .10, .02)], .009, RUBBER, 7)
    k.lathe([(.010, .0), (.018, -.06), (.015, -.06)], (-.080, .11, .02), BLACK, sides=12)
    k.box((.085, .13, .002), (0, .20, .0702), WHITE, bevel=0, fine=2)
    k.text("PULL PIN", .014, (0, .23, .0716), BLACK, font=HEAVY, depth=0, fine=1)
    k.pop()
    k.box((.05, .30, .012), (0, 0, .006), STEEL, bevel=.003)


@f_("exit_sign", 1)
def exit_sign(k, n):
    k.box((.34, .20, .045), (0, 0, .0225), WHITE, bevel=.006)
    k.box((.31, .17, .003), (0, 0, .0455), glow("ff2a1a", 1.4), bevel=0)
    k.text("EXIT", .12, (0, 0, .0475), WHITE, font=HEAVY, depth=0)
    for s in (-1, 1):
        k.cyl(.035, .03, (s * .11, .125, .035), WHITE, (72, s * 12, 0), sides=14)
        k.cyl(.028, .004, (s * .115, .121, .052), glow("fff4d8", .5), (72, s * 12, 0), sides=14, bevel=0, fine=2)


@f_("camera_cctv", 2)
def camera_cctv(k, n):
    """A box on an arm, a dome for the ceiling (hangs from y 0)."""
    if n == 1:
        k.lathe([(.075, 0), (.078, -.02), (.066, -.035)], (0, 0, 0), WHITE, sides=22)
        k.lathe([(0, -.095), (.035, -.088), (.058, -.062), (.064, -.034)], (0, 0, 0), Mat("chrome", "14161a"), sides=20)
        return
    k.box((.08, .11, .012), (0, 0, .006), WHITE, bevel=.003)
    k.tube([(0, 0, .01), (0, .01, .08), (0, .05, .12)], .012, WHITE, 8)
    k.push((0, .08, .15), (16, 0, 0))
    k.box((.075, .070, .21), (0, 0, .02), WHITE, bevel=.008)
    k.box((.090, .006, .25), (0, .040, .035), WHITE, bevel=.002)
    k.cyl(.027, .02, (0, 0, .128), DARK, (90, 0, 0), sides=16)
    k.cyl(.017, .004, (0, 0, .140), Mat("chrome", "2a3a5a"), (90, 0, 0), sides=14, bevel=0)
    k.cyl(.003, .002, (.026, .024, .126), glow("ff3020", 3), (90, 0, 0), sides=6, bevel=0, fine=2)
    k.pop()


@f_("jail_bunk", 1)
def jail_bunk(k, n):
    c = PAINT.of("8a9088")
    for x in (-.40, .40):
        for z in (-.98, .98):
            k.box((.05, 1.55, .05), (x, .775, z), c, bevel=.004)
    for y in (.42, 1.30):
        k.box((.80, .05, 1.96), (0, y, 0), c, bevel=.004)
        k.soft((.74, .09, 1.86), (0, y + .065, 0), Mat("vinyl", "3a5a4a"), puff=.08, round_=.1, n=8)
        k.soft((.48, .09, .28), (0, y + .14, -.76), Mat("vinyl", "3a5a4a"), puff=.4, round_=.4, n=6)
    lay(k, .78, .85, .10, FABRIC.of("8a8a80"), (0, .52, .45), 8, 1.0, 12, 12)
    for i in range(4):
        rod(k, (.42, .55 + i * .24, .55), (.42, .55 + i * .24, .93), .012, c, 6)
