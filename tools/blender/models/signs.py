"""Signs of the businesses in data/brands.json. Front = +z, the middle of the back at the origin.

    <id>.glb.gz      over the shop front, as long as its name needs
    <id>_2.glb.gz    the blade that sticks out from the wall towards +z, read from both sides
"""
import math
import os

from kit import CARD, CAST, CHROME, GLASS, PAINT, PLASTIC, RAW, STEEL, WOOD, ZINC, Mat, glow
from . import model

F = "C:/Windows/Fonts/"
FONT = {"slab": F + "cambriab.ttf", "serif": F + "georgiab.ttf", "old": F + "palab.ttf", "fat": F + "ariblk.ttf", "tall": F + "impact.ttf", "round": F + "trebucbd.ttf", "script": F + "segoescb.ttf", "hand": F + "segoeprb.ttf",
        "ital": F + "georgiaz.ttf", "wide": F + "verdanab.ttf", "plain": F + "bahnschrift.ttf", "caps": F + "constanb.ttf", "swash": F + "palabi.ttf", "comic": F + "comicbd.ttf"}
# The typefaces of data/sign_letters.json, for the chains: SIGN_FONTS is a folder with their .ttf files (tools/sign_letters.py says which).
# Where there is no Windows they stand in for its own.
OPEN = os.environ.get("SIGN_FONTS", "") + "/"
FONT.update({"o_fat": OPEN + "BowlbyOneSC-Regular.ttf", "o_round": OPEN + "Righteous-Regular.ttf", "o_lob": OPEN + "Lobster-Regular.ttf", "o_soft": OPEN + "Pacifico-Regular.ttf", "o_black": OPEN + "ArchivoBlack-Regular.ttf",
             "o_tall": OPEN + "BebasNeue-Regular.ttf", "o_slab": OPEN + "AlfaSlabOne-Regular.ttf", "o_block": OPEN + "Bungee-Regular.ttf", "o_oleo": OPEN + "OleoScript-Bold.ttf", "o_rye": OPEN + "Rye-Regular.ttf", "o_race": OPEN + "BlackOpsOne-Regular.ttf"})
if not os.path.exists(F):
    FONT.update({"slab": FONT["o_slab"], "plain": FONT["o_black"], "serif": FONT["o_slab"], "fat": FONT["o_black"], "tall": FONT["o_tall"], "wide": FONT["o_black"], "round": FONT["o_round"], "script": FONT["o_oleo"]})
GOLD = Mat("ceramic", "c8963a")
IRON = PAINT.of("1f2122")
TAU = math.tau


# ------------------------------------------------------------------------------------------------------------ line work
def ci(x, y, r, a0=0, a1=360, n=18, sq=1.0):
    many = n if abs(a1 - a0) >= 360 else n + 1
    return [(x + math.cos(math.radians(a0 + (a1 - a0) * i / n)) * r, y + math.sin(math.radians(a0 + (a1 - a0) * i / n)) * r * sq) for i in range(many)]


def sm(pts, n=4, close=False):
    """A smooth line through the points."""
    out = []
    m = len(pts)
    for i in range(m if close else m - 1):
        g = (lambda q: pts[q % m]) if close else (lambda q: pts[min(max(q, 0), m - 1)])
        p0, p1, p2, p3 = g(i - 1), g(i), g(i + 1), g(i + 2)
        for q in range(n):
            t = q / n
            out.append(tuple(.5 * (2 * p1[e] + (p2[e] - p0[e]) * t + (2 * p0[e] - 5 * p1[e] + 4 * p2[e] - p3[e]) * t * t + (3 * p1[e] - p0[e] - 3 * p2[e] + p3[e]) * t ** 3) for e in (0, 1)))
    if not close:
        out.append(pts[-1])
    return out


def mir(pts):
    return pts + [(-x, y) for x, y in reversed(pts) if abs(x) > 1e-6]


# Letters as neon tubes bend them: capital 1 high from the baseline, strokes as lists of points. (width, strokes)
def _glyphs():
    g = {}
    g["A"] = (.72, [[(0, 0), (.36, 1), (.72, 0)], [(.13, .34), (.59, .34)]])
    g["B"] = (.60, [[(0, 0), (0, 1), (.30, 1)] + ci(.30, .76, .24, 90, -90, 8) + [(0, .52)], [(.30, .52)] + ci(.33, .26, .26, 90, -90, 8) + [(0, 0)]])
    g["C"] = (.68, [ci(.42, .5, .42, 48, 312, 14, 1.19)])
    g["D"] = (.68, [[(0, 0), (0, 1), (.20, 1)] + ci(.20, .5, .48, 90, -90, 10, 1.04) + [(0, 0)]])
    g["E"] = (.54, [[(.54, 1), (0, 1), (0, 0), (.54, 0)], [(0, .52), (.44, .52)]])
    g["F"] = (.52, [[(.52, 1), (0, 1), (0, 0)], [(0, .52), (.42, .52)]])
    g["G"] = (.74, [ci(.42, .5, .42, 48, 360, 16, 1.19) + [(.50, .5)]])
    g["H"] = (.66, [[(0, 0), (0, 1)], [(.66, 0), (.66, 1)], [(0, .52), (.66, .52)]])
    g["I"] = (.0, [[(0, 0), (0, 1)]])
    g["J"] = (.46, [[(.46, 1), (.46, .24)] + ci(.23, .24, .23, 0, -170, 8)])
    g["K"] = (.62, [[(0, 0), (0, 1)], [(.60, 1), (0, .40)], [(.18, .58), (.62, 0)]])
    g["L"] = (.52, [[(0, 1), (0, 0), (.52, 0)]])
    g["M"] = (.84, [[(0, 0), (.06, 1), (.42, .24), (.78, 1), (.84, 0)]])
    g["N"] = (.68, [[(0, 0), (0, 1)], [(0, 1), (.68, 0)], [(.68, 0), (.68, 1)]])
    g["O"] = (.84, [ci(.42, .5, .42, 90, 440, 20, 1.19)])
    g["P"] = (.58, [[(0, 0), (0, 1), (.31, 1)] + ci(.31, .73, .27, 90, -90, 8) + [(0, .46)]])
    g["Q"] = (.84, [ci(.42, .5, .42, 90, 440, 20, 1.19), [(.52, .24), (.80, -.04)]])
    g["R"] = (.60, [[(0, 0), (0, 1), (.31, 1)] + ci(.31, .74, .26, 90, -90, 8) + [(0, .48)], [(.30, .48), (.60, 0)]])
    g["S"] = (.56, [sm([(.54, .84), (.40, .985), (.20, .97), (.05, .82), (.10, .62), (.30, .52), (.49, .39), (.54, .20), (.38, .02), (.16, .015), (.0, .17)], 3)])
    g["T"] = (.62, [[(0, 1), (.62, 1)], [(.31, 1), (.31, 0)]])
    g["U"] = (.64, [[(0, 1), (0, .32)] + ci(.32, .32, .32, 180, 360, 10) + [(.64, 1)]])
    g["V"] = (.68, [[(0, 1), (.34, 0), (.68, 1)]])
    g["W"] = (.96, [[(0, 1), (.22, 0), (.48, .80), (.74, 0), (.96, 1)]])
    g["X"] = (.64, [[(0, 0), (.64, 1)], [(0, 1), (.64, 0)]])
    g["Y"] = (.66, [[(0, 1), (.33, .48), (.66, 1)], [(.33, .48), (.33, 0)]])
    g["Z"] = (.60, [[(0, 1), (.60, 1)], [(.60, 1), (0, 0)], [(0, 0), (.60, 0)]])
    g["&"] = (.70, [sm([(.70, .02), (.44, .36), (.16, .72), (.24, .97), (.42, .92), (.42, .72), (.12, .46), (.02, .22), (.18, .02), (.42, .06), (.62, .40)], 3)])
    g["'"] = (.04, [[(.04, 1), (0, .80)]])
    g["."] = (.02, [[(0, 0), (.02, .03)]])
    g["-"] = (.34, [[(0, .5), (.34, .5)]])
    g[" "] = (.26, [])
    return g


GLYPHS = _glyphs()


def word_width(s, high, gap=.24):
    return (sum(GLYPHS[c][0] + gap for c in s) - gap) * high


def neon(k, s, high, at, color, r=None, ghost=None, gap=.24, power=2.2, down=False):
    """A word in bent tubes, middle at `at`. ghost = the painted letter behind it. down = one letter under the other."""
    r = r or max(high * .030, .007)
    x = -word_width(s, high, gap) / 2 if not down else 0
    y = -high / 2
    for i, c in enumerate(s):
        w, strokes = GLYPHS[c]
        if down:
            x = -w * high / 2
            y = (len(s) / 2 - i - .5) * high * 1.22 - high / 2
        for p in strokes:
            q = [(at[0] + x + a * high, at[1] + y + b * high) for a, b in p]
            stroke(k, q, at[2], r, color, ghost, power)
        x += (w + gap) * high
    return x


def stroke(k, pts, z, r, color, ghost=None, power=2.2, close=False):
    if ghost:
        k.tube([(x, y, z - .024) for x, y in pts], r * 3.0, ghost, 6, close=close, flat=.35, fine=2)
    k.tube([(x, y, z) for x, y in pts], r * (1 if k.lod < 2 else 1.6), glow(color, power), 6 if k.lod == 0 else 4, close=close, least=3)
    if not close and k.lod == 0:                      # blacked out ends and the glass posts that hold it
        for x, y in (pts[0], pts[-1]):
            k.cyl(r * 1.15, .022, (x, y, z - .012), PLASTIC.of("0c0c0d"), (90, 0, 0), sides=6, bevel=0, fine=1)


# --------------------------------------------------------------------------------------------------------------- pictures
# Each in a square 1 wide: [(filled, points, which color)], front one last. Colors: 0 main, 1 second, 2 dark, 3 white.
def outline_box(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def star(n, r0, r1, turn=90, x=0, y=0):
    return [(x + math.cos(math.radians(turn + i * 180 / n)) * (r0 if i % 2 == 0 else r1), y + math.sin(math.radians(turn + i * 180 / n)) * (r0 if i % 2 == 0 else r1)) for i in range(n * 2)]


def fir(x, y, h, w):
    return [(x + a * w, y + b * h) for a, b in mir([(0, 1), (.22, .70), (.12, .70), (.34, .42), (.20, .42), (.48, .10), (.07, .10), (.07, -.06)])]


def bird(x, y, s, up=.0):
    return [(x + a * s, y + b * s) for a, b in sm([(-.50, .20 + up), (-.30, .28), (-.08, .10), (0, .02), (.10, .12), (.32, .30), (.52, .20 + up), (.30, .17), (.13, -.02), (.02, -.12), (-.12, -.02), (-.30, .16)], 3, True)]


def fish(x, y, s, f=1):
    return [(x + a * s * f, y + b * s) for a, b in sm([(.50, 0), (.30, .16), (.02, .20), (-.24, .08)], 4) + [(-.50, .20), (-.42, 0), (-.50, -.20)] + sm([(-.24, -.08), (.02, -.20), (.30, -.16)], 4)]


def wave(y, a=.05, n=3, w=.48):
    return [(-w + 2 * w * i / (n * 8), y + a * math.sin(TAU * i / 8)) for i in range(n * 8 + 1)]


def drop(x, y, s):
    return [(x, y + s)] + ci(x, y, s * .52, 25, -205, 10)


SHIELD = sm([(0, -.50), (-.26, -.34), (-.42, -.06), (-.42, .28)], 3) + [(-.44, .38), (-.30, .36), (-.14, .46), (0, .40), (.14, .46), (.30, .36), (.44, .38)] + sm([(.42, .28), (.42, -.06), (.26, -.34), (.02, -.49)], 3)
CUP = [(-.34, .12), (.24, .12), (.20, -.26), (.12, -.36), (-.22, -.36), (-.30, -.26)]
STEAM = [sm([(x, .20), (x + .05, .28), (x - .04, .37), (x + .03, .47)], 4) for x in (-.18, -.04, .10)]
PICTURES = {
    "county_sheriff": [(1, star(7, .50, .27), 0), (1, ci(0, 0, .25), 2), (1, star(5, .19, .08), 0)] + [(1, ci(math.cos(math.radians(90 + i * 360 / 7)) * .47, math.sin(math.radians(90 + i * 360 / 7)) * .47, .045, n=8), 0) for i in range(7)],
    "state_patrol": [(1, SHIELD, 0), (1, [(x * .86, y * .86) for x, y in SHIELD], 1), (1, fir(-.18, -.22, .40, .34), 3), (1, fir(.18, -.22, .40, .34), 3), (1, fir(0, -.30, .60, .46), 3)],
    "gannet": [(1, ci(0, 0, .50, n=28), 1), (1, sm([(-.40, .22), (-.18, .24), (.02, .10), (.16, .30), (.34, .40), (.24, .20), (.16, .02), (.24, -.12), (.36, -.34), (.14, -.20), (-.04, -.12), (-.20, .02)], 3, True), 3), (1, [(.23, -.13), (.42, -.42), (.15, -.20)], 0)],
    "ridgeline": [(1, [(-.50, -.32), (-.18, .22), (-.06, .06), (.12, .40), (.50, -.32)], 0), (1, [(.12, .40), (.0, .17), (.07, .20), (.12, .13), (.18, .20), (.235, .17)], 3), (1, [(-.18, .22), (-.28, .05), (-.20, .08), (-.15, .02), (-.11, .11)], 3), (0, wave(-.42, .025, 2), 1)],
    "volta": [(1, ci(0, .04, .46, -62, 242, 24) + [(-.42, -.40), (-.42, -.50), (-.12, -.50), (-.12, -.33)] + ci(0, .04, .29, 243, -63, 20) + [(.12, -.33), (.12, -.50), (.42, -.50), (.42, -.40)], 0), (1, [(.06, .26), (-.12, .0), (-.01, .0), (-.06, -.24), (.13, .07), (.02, .07)], 1)],
    "otter": [(1, ci(-.27, .30, .10, n=12), 1), (1, ci(.27, .30, .10, n=12), 1), (1, sm(mir([(0, .40), (.24, .34), (.38, .10), (.33, -.16), (.16, -.32), (0, -.35)]), 3, True), 1), (1, ci(-.14, .12, .045, n=10), 2), (1, ci(.14, .12, .045, n=10), 2), (1, sm(mir([(0, .02), (.13, -.02), (.18, -.13), (.08, -.21), (0, -.20)]), 3, True), 3),
              (1, [(-.06, .0), (.06, .0), (0, -.08)], 2), (0, [(.12, -.10), (.36, -.05)], 3), (0, [(.12, -.14), (.35, -.16)], 3), (0, [(-.12, -.10), (-.36, -.05)], 3), (0, [(-.12, -.14), (-.35, -.16)], 3), (1, ci(-.40, -.36, .08, n=12), 0), (1, ci(-.24, -.44, .05, n=10), 0), (1, ci(.42, -.34, .10, n=12), 0), (1, ci(.44, .42, .06, n=10), 0)],
    "evergreen_tow": [(1, fir(-.22, -.44, .84, .50), 1), (0, [(.16, .50), (.16, .16)] + sm([(.16, .16), (.34, .02), (.34, -.20), (.16, -.34), (-.02, -.24), (-.02, -.12)], 4), 0), (1, ci(.16, .20, .085, n=14), 0)],
    "corner_stop": [(1, ci(0, 0, .48, 22.5, 382.5, 8), 1), (1, [(-.30, -.10), (-.30, .10), (.02, .10), (.02, .26), (.32, 0), (.02, -.26), (.02, -.10)], 0)],
    "salt_and_iron": [(1, [(-.46, .10), (-.20, .16), (.42, .16), (.42, .04), (.22, -.02), (.14, -.18), (.30, -.32), (.30, -.42), (-.26, -.42), (-.26, -.32), (-.10, -.18), (-.12, -.04), (-.30, .02)], 0), (1, [(-.02, .20), (.20, .20), (.17, .42), (.01, .42)], 3), (1, ci(.09, .42, .08, 0, 180, 8), 1)] + [(1, ci(x, y, .018, n=6), 3) for x, y in ((-.18, .34), (-.25, .26), (-.15, .25), (-.30, .38))],
    "the_bilge": [(1, sm([(-.30, -.34), (-.38, 0), (-.30, .34)], 5) + sm([(.30, .34), (.38, 0), (.30, -.34)], 5), 1), (0, [(-.34, .18), (.34, .18)], 2), (0, [(-.34, -.18), (.34, -.18)], 2), (0, [(-.12, .34), (-.14, 0), (-.12, -.34)], 2), (0, [(.12, .34), (.14, 0), (.12, -.34)], 2), (1, ci(0, -.02, .055, n=10), 0), (0, sm([(0, -.04), (.02, -.20), (.10, -.36), (.04, -.50)], 4), 0), (0, wave(-.46, .03, 3, .46), 0)],
    "lucky_gull": [(1, bird(0, .16, 1.0), 3), (1, [(.02, .06), (.12, .02), (.03, -.02)], 0)] + [(1, sm([(0, -.20), (c * .10 - s * .09, -.20 + s * .10 + c * .09), (c * .20 - s * .06, -.20 + s * .20 + c * .06), (c * .16, -.20 + s * .16), (c * .20 + s * .06, -.20 + s * .20 - c * .06), (c * .10 + s * .09, -.20 + s * .10 - c * .09)], 3, True), 1) for c, s in ((1, 0), (0, 1), (-1, 0), (0, -1))] + [(0, sm([(.03, -.26), (.10, -.38), (.20, -.46)], 3), 1)],
    "low_tide": [(1, ci(0, .16, .30, 60, 300, 16) + ci(.12, .16, .24, 290, 70, 14), 0), (0, wave(-.20, .05), 1), (0, wave(-.33, .05), 1), (0, wave(-.46, .05), 1), (1, star(4, .07, .02, 90, .22, .30), 3)],
    "brinehouse": [(1, sm(mir([(0, .10), (.20, .08), (.30, -.06), (.22, -.20), (0, -.26)]), 3, True), 0), (0, sm([(.26, 0), (.40, .10), (.36, .26)], 3), 0), (0, sm([(-.26, 0), (-.40, .10), (-.36, .26)], 3), 0), (1, ci(.36, .34, .12, 100, 380, 12) + [(.36, .32)], 0), (1, [(-x, y) for x, y in ci(.36, .34, .12, 100, 380, 12) + [(.36, .32)]], 0)] + [(0, [(s * .24, -.10 - i * .05), (s * .42, -.12 - i * .09), (s * .46, -.24 - i * .09)], 0) for s in (-1, 1) for i in range(3)] + [(1, ci(s * .08, .15, .035, n=8), 3) for s in (-1, 1)],
    "drizzle": [(1, sm([(-.40, .02), (-.44, .16), (-.32, .27), (-.20, .26), (-.10, .42), (.10, .43), (.21, .30), (.36, .28), (.44, .14), (.38, .02)], 3, True), 3)] + [(1, drop(x, y, .10), 0) for x, y in ((-.26, -.16), (0, -.12), (.26, -.16), (-.13, -.36), (.13, -.36))],
    "second_cup": [(1, CUP, 0), (0, sm([(.24, .06), (.40, .04), (.38, -.16), (.20, -.20)], 4), 0)] + [(0, s, 1) for s in STEAM] + [(1, [(-.44, -.40), (.34, -.40), (.28, -.46), (-.38, -.46)], 1)],
    "pho_harbor": [(1, [(-.44, .02)] + ci(0, .02, .44, 180, 360, 14, .82) + [(.44, .02)], 0), (1, [(-.16, -.32), (.16, -.32), (.20, -.42), (-.20, -.42)], 0), (0, sm([(-.34, .06), (-.20, .14), (-.06, .07), (.08, .14), (.24, .06), (.34, .12)], 3), 3), (0, [(-.02, .08), (.36, .48)], 1), (0, [(.08, .08), (.46, .42)], 1), (0, wave(-.13, .03, 3, .34), 3)],
    "chowder": [(1, [(-.36, .10), (.36, .10), (.33, -.32), (.24, -.40), (-.24, -.40), (-.33, -.32)], 0), (1, [(-.40, .17), (.40, .17), (.40, .10), (-.40, .10)], 1), (0, sm([(.36, 0), (.47, -.02), (.47, -.14), (.35, -.14)], 3), 0), (0, sm([(-.36, 0), (-.47, -.02), (-.47, -.14), (-.35, -.14)], 3), 0), (0, [(.05, .17), (.28, .48)], 3), (1, sm([(-.14, -.02), (0, -.06), (.12, -.02), (.14, -.16), (0, -.28), (-.14, -.16)], 3, True), 3)] + [(0, [(a * .3, -.24), (a, -.07)], 2) for a in (-.08, 0, .08)],
    "net_loft": [(1, ci(0, 0, .48, n=26), 1), (1, ci(0, 0, .27, n=22), 2)] + [(1, ci(0, 0, .48, a - 16, a + 16, 5) + ci(0, 0, .27, a + 16, a - 16, 5), 0) for a in (45, 135, 225, 315)] + [(0, [(x, -math.sqrt(max(.07 - x * x, 0))), (x, math.sqrt(max(.07 - x * x, 0)))], 3) for x in (-.14, 0, .14)] + [(0, [(-math.sqrt(max(.07 - x * x, 0)), x), (math.sqrt(max(.07 - x * x, 0)), x)], 3) for x in (-.14, 0, .14)],
    "fogline": [(1, ci(0, 0, .48, n=30), 2), (0, ci(0, 0, .42, 20, 100, 8), 1), (0, ci(0, 0, .35, 200, 290, 8), 1), (0, ci(0, 0, .28, 30, 110, 8), 1), (1, ci(0, 0, .19, n=20), 0), (1, ci(0, 0, .035, n=8), 3)],
    "pawnbroker": [(0, [(0, .50), (0, .36)], 1), (0, [(-.28, .22), (-.28, .30), (.28, .30), (.28, .22)], 1), (0, [(0, .30), (0, -.04)], 1), (1, ci(-.28, .06, .17), 0), (1, ci(.28, .06, .17), 0), (1, ci(0, -.24, .19), 0)],
    "moss_books": [(1, sm([(0, -.26), (-.20, -.18), (-.46, -.24)], 4) + sm([(-.46, .22), (-.20, .28), (0, .20)], 4), 3), (1, sm([(0, -.26), (.20, -.18), (.46, -.24)], 4) + sm([(.46, .22), (.20, .28), (0, .20)], 4), 3), (0, [(0, .20), (0, -.27)], 2)] + [(0, sm([(s * .08, y), (s * .24, y + .05), (s * .38, y + .01)], 3), 2) for s in (-1, 1) for y in (.08, -.02, -.12)] + [(1, sm([(-.50, -.26), (-.42, -.18), (-.30, -.26), (-.16, -.24), (-.04, -.34), (.10, -.27), (.24, -.31), (.40, -.22), (.50, -.30), (.30, -.42), (0, -.44), (-.32, -.42)], 3, True), 0), (1, sm([(.30, .28), (.34, .44), (.48, .46), (.44, .32)], 3, True), 0)],
    "tackle": [(1, fish(-.04, .12, .86), 0), (1, ci(.22, .16, .035, n=8), 2), (0, sm([(.02, .20), (-.06, .12), (.02, .03)], 3), 2), (0, [(.44, .50), (.40, .14)] + sm([(.40, .14), (.36, -.20), (.16, -.42), (-.06, -.32), (-.08, -.14)], 4), 1), (1, [(-.08, -.10), (-.15, -.24), (-.03, -.21)], 1)],
    "raincheck": [(1, [(0, .44)] + ci(0, .04, .46, 80, 0, 8, .82) + ci(.345, .04, .115, 0, 180, 5, .5) + ci(.115, .04, .115, 0, 180, 5, .5) + ci(-.115, .04, .115, 0, 180, 5, .5) + ci(-.345, .04, .115, 0, 180, 5, .5) + ci(0, .04, .46, 180, 100, 8, .82), 0), (0, [(0, .02), (0, -.34)] + ci(.08, -.34, .08, 180, 350, 7), 1), (0, sm([(0, .42), (-.09, .26), (-.12, .08)], 4), 2), (0, sm([(0, .42), (.09, .26), (.12, .08)], 4), 2)] + [(1, drop(x, y, .07), 3) for x, y in ((-.34, -.14), (-.20, -.32), (.30, -.18), (.40, -.36))],
    "suds": [(1, ci(-.10, -.10, .30, n=22), 0), (1, ci(.26, .14, .20), 0), (1, ci(-.26, .32, .14), 0), (1, ci(.30, -.30, .11, n=14), 0), (1, ci(.08, .40, .08, n=12), 0), (0, ci(-.10, -.10, .22, 110, 170, 5), 3), (0, ci(.26, .14, .14, 110, 170, 5), 3), (0, ci(-.26, .32, .09, 110, 170, 4), 3)],
    "smokes": [(1, [(-.46, -.26), (.22, -.26), (.22, -.12), (-.46, -.12)], 3), (1, [(.22, -.26), (.36, -.26), (.36, -.12), (.22, -.12)], 1), (0, sm([(.40, -.08), (.48, .08), (.32, .18), (.42, .32), (.28, .48)], 4), 0), (0, sm([(.30, -.04), (.34, .06), (.20, .16), (.27, .30), (.12, .44)], 4), 0), (0, sm([(-.30, -.12), (-.24, .06), (-.36, .20), (-.26, .42)], 4), 0), (1, sm([(-.27, .06), (-.10, .12), (-.02, .24), (-.18, .20)], 3, True), 0), (1, sm([(-.34, .20), (-.46, .26), (-.50, .38), (-.36, .32)], 3, True), 0)],
    "hardware": [(1, [(-.50, .02), (.18, .20), (.18, -.10), (-.50, -.08)], 3), (1, sm([(.16, .24), (.38, .24), (.48, .10), (.40, -.06), (.46, -.20), (.30, -.24), (.16, -.12)], 3, True), 0), (1, ci(.32, .05, .06, n=10, sq=1.5), 2)] + [(1, [(-.48 + i * .072, -.08), (-.41 + i * .072, -.085), (-.44 + i * .072, -.13)], 3) for i in range(9)] + [(0, sm([(-.36, -.30), (-.10, -.24), (.10, -.36), (.34, -.30)], 4), 1), (0, sm([(-.36, -.36), (-.10, -.30), (.10, -.42), (.34, -.36)], 4), 1)],
    "mariner_hotel": [(0, ci(0, .38, .09, 0, 360, 12), 0), (0, [(0, .29), (0, -.42)], 0), (0, [(-.20, .18), (.20, .18)], 0), (0, sm([(-.40, -.10), (-.34, -.30), (0, -.44), (.34, -.30), (.40, -.10)], 5), 0), (1, [(-.40, -.02), (-.50, -.18), (-.30, -.16)], 0), (1, [(.40, -.02), (.50, -.18), (.30, -.16)], 0), (0, sm([(.09, .40), (.24, .30), (.02, .06), (-.14, -.08), (.10, -.22), (.18, -.32)], 4), 1)],
    "alder_house": [(1, sm(mir([(0, .46), (.22, .28), (.32, .02), (.22, -.20), (0, -.30)]), 3, True), 1), (0, [(0, .34), (0, -.48)], 0)] + [(0, [(0, y), (s * w, y + .13)], 0) for s in (-1, 1) for y, w in ((.12, .14), (-.02, .20), (-.16, .19))],
    "cannery_row": [(1, ci(0, 0, .50, 0, 180, 14, .62) + ci(0, -.10, .50, 180, 360, 14, .62), 1), (1, ci(0, 0, .42, n=26, sq=.60), 2), (1, fish(-.02, .08, .62), 3), (1, fish(.02, -.10, .62, -1), 3), (0, sm([(.36, .22), (.50, .36), (.38, .44), (.30, .32)], 3), 0)],
    "halberd": [(0, [(-.36, -.50), (.12, .28)], 1), (1, [(.12, .28), (.28, .50), (.22, .22)], 3), (1, sm([(.10, .20), (-.08, .36), (-.34, .36), (-.26, .18), (-.24, .02), (.0, .04)], 3, True), 0), (1, [(.12, .16), (.38, .10), (.30, .02), (.06, .06)], 0), (0, [(.02, -.24), (.46, -.24)], 1), (0, [(.06, -.34), (.40, -.34)], 1), (0, [(.10, -.44), (.34, -.44)], 1)],
    "osprey": [(1, bird(0, .10, 1.0, .10), 2), (1, sm([(-.06, .16), (0, .24), (.07, .16), (0, .10)], 3, True), 3)] + [(0, [(math.cos(math.radians(a)) * .02, -.24 + math.sin(math.radians(a)) * .02), (math.cos(math.radians(a)) * .22, -.24 + math.sin(math.radians(a)) * .22)], 0) for a in range(30, 390, 60)] + [(0, [(math.cos(math.radians(a + d)) * .19, -.24 + math.sin(math.radians(a + d)) * .19), (math.cos(math.radians(a)) * .12, -.24 + math.sin(math.radians(a)) * .12), (math.cos(math.radians(a - d)) * .19, -.24 + math.sin(math.radians(a - d)) * .19)], 0) for a in range(30, 390, 60) for d in (18,)],
    "rope_works": [(0, ci(-.17, 0, .25, 0, 360, 18), 0), (0, ci(.17, 0, .25, 0, 360, 18), 0), (0, ci(-.17, 0, .15, 0, 360, 16), 1), (0, ci(.17, 0, .15, 0, 360, 16), 1), (0, sm([(-.42, -.20), (-.20, -.36), (0, -.30), (.20, -.36), (.42, -.20)], 4), 0)],
    "cedar_federal": [(1, ci(0, 0, .49, n=28), 0), (1, ci(0, 0, .43, n=28), 2), (1, fir(0, -.30, .64, .62), 0)],
    "northlight": [(1, star(4, .50, .10), 0), (1, star(4, .30, .09, 45), 1), (1, ci(0, 0, .07, n=12), 3)],
    "tern_and_vale": [(0, [(0, .40), (0, -.36)], 0), (0, sm([(-.36, .24), (0, .32), (.36, .24)], 4), 0), (1, [(-.18, -.36), (.18, -.36), (.14, -.44), (-.14, -.44)], 0), (1, ci(0, .42, .05, n=10), 0)] + [(0, [(s * .36, .24), (s * .36 - .13, -.06)], 0) for s in (-1, 1)] + [(0, [(s * .36, .24), (s * .36 + .13, -.06)], 0) for s in (-1, 1)] + [(1, [(s * .36 - .15, -.06)] + ci(s * .36, -.06, .15, 180, 360, 8, .7) + [(s * .36 + .15, -.06)], 0) for s in (-1, 1)],
    # the chains
    "jiffy_owl": [(1, sm(mir([(0, .30), (.18, .34), (.40, .47), (.42, .10), (.36, -.24), (0, -.46)]), 3, True), 0), (1, ci(-.19, .12, .17), 3), (1, ci(.19, .12, .17), 3), (1, ci(-.16, .12, .075, n=12), 2), (1, ci(.16, .12, .075, n=12), 2), (1, [(-.07, .0), (.07, .0), (0, -.16)], 1)] + [(0, sm([(x - .07, y), (x, y - .06), (x + .07, y)], 3), 3) for x, y in ((-.12, -.22), (.12, -.22), (0, -.31))],
    "dapper_donut": [(1, ci(0, -.10, .37, n=28), 1), (1, ci(0, -.09, .32, n=26), 0), (1, ci(0, -.10, .12, n=16), 2), (1, [(-.34, .22), (.34, .22), (.34, .28), (-.34, .28)], 2), (1, [(-.20, .28), (.20, .28), (.22, .50), (-.22, .50)], 2), (1, [(-.205, .30), (.205, .30), (.21, .35), (-.21, .35)], 0)] + [(0, [(math.cos(a) * .22 - .025, -.10 + math.sin(a) * .22), (math.cos(a) * .22 + .025, -.09 + math.sin(a) * .22 + .02)], 3) for a in (.2, 1.1, 2.2, 3.3, 4.2, 5.4)],
    "big_wedge": [(1, [(-.44, .26), (.44, .26), (0, -.48)], 0), (1, sm([(-.48, .24), (-.44, .40), (0, .48), (.44, .40), (.48, .24), (0, .32)], 4, True), 1), (1, ci(-.15, .12, .09, n=14), 2), (1, ci(.17, .10, .09, n=14), 2), (1, ci(.01, -.14, .08, n=14), 2), (0, sm([(-.02, .24), (.03, .17), (.0, .10)], 3), 3)],
    "burly_burger": [(1, ci(0, .06, .44, 0, 180, 16, .86) + [(-.44, .04), (.44, .04)], 0), (1, sm([(-.46, .02), (-.30, -.08), (-.14, .0), (.02, -.09), (.18, .0), (.32, -.08), (.46, .02), (.44, .07), (-.44, .07)], 3, True), 1), (1, [(-.43, -.07), (.43, -.07), (.43, -.21), (-.43, -.21)], 2), (1, [(-.42, -.23), (.42, -.23), (.36, -.40), (-.36, -.40)], 0)] + [(0, [(x, y), (x + .05, y + .02)], 3) for x, y in ((-.24, .22), (-.05, .32), (.14, .24), (.02, .16), (.27, .14))],
    "yardstick": [(1, sm([(-.48, -.02), (-.40, .20), (0, .26), (.40, .20), (.48, -.02)], 4), 0), (1, sm([(-.48, -.03), (-.28, -.11), (-.08, -.03), (.12, -.11), (.30, -.03), (.48, -.05), (.47, .02), (-.47, .02)], 3, True), 1), (1, [(-.47, -.12), (.47, -.12), (.40, -.26), (-.40, -.26)], 0)] + [(0, [(-.44 + i * .11, -.34), (-.44 + i * .11, -.34 - (.12 if i % 4 == 0 else .07))], 3) for i in range(9)],
    "pillworth": [(1, ci(0, 0, .48, n=30), 1), (1, [(math.cos(q) * x - math.sin(q) * y, math.sin(q) * x + math.cos(q) * y) for q in (.7,) for x, y in ci(.17, 0, .16, -90, 90, 9) + [(0, .16), (0, -.16)]], 0), (1, [(math.cos(q) * x - math.sin(q) * y, math.sin(q) * x + math.cos(q) * y) for q in (.7,) for x, y in [(0, -.16), (0, .16)] + ci(-.17, 0, .16, 90, 270, 9)], 3)],
    "foothills": [(1, [(-.20, .46), (.16, .46), (.15, .06), (.40, -.08), (.46, -.26), (-.24, -.26)], 0), (1, [(-.26, -.27), (.48, -.27), (.48, -.38), (-.26, -.38)], 2)] + [(1, [(-.25 + i * .15, -.38), (-.16 + i * .15, -.38), (-.17 + i * .15, -.44), (-.24 + i * .15, -.44)], 2) for i in range(5)] + [(0, [(-.02, y), (.15, y - .04)], 3) for y in (.36, .24, .12)] + [(1, [(-.50, -.44), (-.36, -.10), (-.26, -.30), (-.26, -.44)], 1)],
    "circuit_barn": [(1, [(-.44, -.44), (.44, -.44), (.44, .10), (.26, .38), (0, .50), (-.26, .38), (-.44, .10)], 0), (1, [(-.24, -.42), (.24, -.42), (.24, .08), (-.24, .08)], 2), (0, [(0, .08), (0, -.10), (-.14, -.10), (-.14, -.28)], 1), (0, [(0, -.10), (.14, -.10), (.14, -.28)], 1), (1, ci(-.14, -.30, .04, n=10), 1), (1, ci(.14, -.30, .04, n=10), 1), (0, [(-.44, .10), (-.26, .38), (0, .50), (.26, .38), (.44, .10)], 3), (1, [(.04, .40), (-.09, .22), (.0, .22), (-.04, .11), (.10, .28), (.01, .28)], 3)],
    "critter_depot": [(1, sm(mir([(0, .06), (.18, .02), (.30, -.20), (.22, -.40), (0, -.33)]), 4, True), 0), (1, ci(-.36, .02, .11, n=14, sq=1.3), 0), (1, ci(.36, .02, .11, n=14, sq=1.3), 0), (1, ci(-.14, .28, .12, n=14, sq=1.35), 0), (1, ci(.14, .28, .12, n=14, sq=1.35), 0), (1, sm(mir([(0, -.12), (.07, -.05), (.14, -.12), (.0, -.28)]), 3, True), 1)],
    "mattress_barge": [(1, [(-.50, -.08), (.50, -.08), (.38, -.34), (-.38, -.34)], 0), (1, outline_box(-.36, .02, .36, .16), 3), (1, outline_box(-.36, -.06, .36, .0), 1), (1, sm([(-.34, .17), (-.30, .28), (-.14, .28), (-.10, .17)], 3), 3), (0, wave(-.42, .03, 3), 1), (0, [(.04, .50), (.18, .50), (.04, .34), (.18, .34)], 1), (0, [(.26, .40), (.36, .40), (.26, .28), (.36, .28)], 1)],
    "cork_barn": [(1, sm([(-.26, -.46), (-.34, 0), (-.26, .30)], 4) + sm([(.26, .30), (.34, 0), (.26, -.46)], 4), 0), (0, [(-.30, .16), (.30, .16)], 2), (0, [(-.31, -.30), (.31, -.30)], 2), (1, ci(0, -.07, .13, n=16), 1), (1, [(-.09, .30), (.09, .30), (.11, .48), (-.11, .48)], 1), (0, sm([(0, -.02), (.05, -.10), (-.04, -.13)], 3), 3)],
    "penguin_hut": [(1, ci(0, .02, .44, n=28, sq=1.06), 2), (1, sm(mir([(0, .20), (.10, .26), (.25, .22), (.28, .0), (.20, -.30), (0, -.40)]), 3, True), 3), (1, ci(-.12, .13, .045, n=10), 2), (1, ci(.12, .13, .045, n=10), 2), (1, [(-.09, .05), (.09, .05), (0, -.08)], 0), (1, [(-.36, .32), (.36, .32), (.30, .42), (0, .52), (-.30, .42)], 1), (1, ci(0, .50, .06, n=10), 3)],
    "noodle_comet": [(1, ci(.12, .10, .34, n=24), 0), (1, ci(.12, .10, .25, n=20), 2), (0, sm([(-.04, .12), (.06, .20), (.16, .10), (.28, .18)], 4), 3), (0, sm([(-.04, .02), (.06, .10), (.16, .0), (.28, .08)], 4), 3)] + [(0, sm([(.0 - i * .03, -.22 + i * .13), (-.22, -.32 + i * .11), (-.34, -.28 + i * .10), (-.50, -.44 + i * .12)], 4), 1) for i in range(3)] + [(1, star(4, .10, .03, 90, -.30, .34), 3)],
    "drydock_inn": [(0, ci(0, .30, .13, n=16), 0), (0, [(0, .17), (0, -.46)], 0), (0, [(0, -.30), (.18, -.30), (.18, -.44)], 0), (0, [(0, -.16), (.12, -.16)], 0), (1, sm([(.22, .46), (.40, .42), (.46, .22), (.36, .06), (.44, .30), (.34, .42)], 3, True), 1), (0, wave(-.52, .02, 3, .34), 1)],
    "patch_and_go": [(1, [(-.17, -.48), (.17, -.48), (.17, -.17), (.48, -.17), (.48, .17), (.17, .17), (.17, .48), (-.17, .48), (-.17, .17), (-.48, .17), (-.48, -.17), (-.17, -.17)], 0), (0, [(-.40, .0), (-.14, .0), (-.06, .22), (.06, -.22), (.14, .0), (.26, .0)], 3), (1, [(.22, .10), (.42, .0), (.22, -.10)], 3)],
    "rowdys": [(1, SHIELD, 0), (1, [(x * .84, y * .84) for x, y in SHIELD], 2), (1, [(-.22, .16), (.12, .16), (.10, -.26), (-.20, -.26)], 1), (0, sm([(.12, .08), (.26, .06), (.24, -.14), (.11, -.18)], 4), 1), (1, sm([(-.26, .14), (-.24, .26), (-.10, .24), (-.04, .30), (.08, .24), (.16, .24), (.14, .14)], 3, True), 3)],
}


def picture(k, name, size, at, colors, lit, z=.0):
    """The brand's picture. lit = "neon" (tubes along every line), "glow" (shapes that shine) or "" (cut and painted)."""
    k.push(at)
    n = 0
    for filled, pts, c in PICTURES[name]:
        p = [(x * size, y * size) for x, y in pts]
        n += 1
        col = colors[c]
        if lit == "neon":
            if c == 2 and filled:
                k.cut(p, .008, (0, 0, .008 + n * .0008), PAINT.of("0e0f10"), fine=2)
                continue
            if c == 2:
                continue
            if filled:
                k.cut(p, .006, (0, 0, .006 + n * .0008), PAINT.of(col).shade(.35), fine=2)
                if len(p) > 9 or size > .5:
                    stroke(k, p, .040, size * .014, col, None, close=True)
            else:
                stroke(k, p, .040, size * .014, col, None)
        else:
            m = glow(col, 1.1) if lit and c != 2 else PAINT.of(col)
            if filled:
                k.cut(p, .016, (0, 0, .010 + n * .0035), m, bevel=.003 if not lit else 0)
            else:
                k.tube([(x, y, .014 + n * .0035) for x, y in p], size * .024, m, 6, flat=.5)
    k.pop()


# --------------------------------------------------------------------------------------------------------------- the rest
def outline(shape, w, h):
    a, b = w / 2, h / 2
    if shape == "pill":
        return ci(a - b, 0, b, -90, 90, 10) + ci(-a + b, 0, b, 90, 270, 10)
    if shape == "arch":                               # the top bows up
        return [(-a, -b), (a, -b), (a, b * .55)] + [(a * math.cos(math.radians(q)) * 1.0, b * .55 + math.sin(math.radians(q)) * b * .75) for q in range(15, 180, 15)] + [(-a, b * .55)]
    if shape == "notch":
        c = h * .16
        return [(-a + c, -b), (a - c, -b), (a - c, -b + c), (a, -b + c), (a, b - c), (a - c, b - c), (a - c, b), (-a + c, b), (-a + c, b - c), (-a, b - c), (-a, -b + c), (-a + c, -b + c)]
    if shape == "scoop":
        c = h * .20
        return ci(-a, -b, c, 90, 0, 5) + ci(a, -b, c, 180, 90, 5) + ci(a, b, c, 270, 180, 5) + ci(-a, b, c, 360, 270, 5)
    if shape == "ribbon":
        c = h * .32
        return [(-a, -b), (a, -b), (a - c, 0), (a, b), (-a, b), (-a + c, 0)]
    if shape == "crown":                              # raised in the middle
        c = h * .22
        return [(-a, -b), (a, -b), (a, b - c), (a * .42, b - c), (a * .34, b), (-a * .34, b), (-a * .42, b - c), (-a, b - c)]
    if shape == "point":
        c = h * .4
        return [(-a, -b), (a - c, -b), (a, 0), (a - c, b), (-a, b)]
    if shape == "oval":
        return [(math.copysign(abs(math.cos(q)) ** .6, math.cos(q)) * a, math.copysign(abs(math.sin(q)) ** .8, math.sin(q)) * b) for q in [TAU * i / 40 for i in range(40)]]
    if shape == "round":
        c = min(a, b) * .35
        return ci(a - c, -b + c, c, -90, 0, 4) + ci(a - c, b - c, c, 0, 90, 4) + ci(-a + c, b - c, c, 90, 180, 4) + ci(-a + c, -b + c, c, 180, 270, 4)
    return [(-a, -b), (a, -b), (a, b), (-a, b)]


def inset(o, by):
    """The outline drawn `by` further in."""
    n = len(o)
    area = sum(o[i][0] * o[(i + 1) % n][1] - o[(i + 1) % n][0] * o[i][1] for i in range(n))
    s = 1 if area > 0 else -1
    out = []
    for i in range(n):
        (ax, ay), (bx, by_), (cx, cy) = o[i - 1], o[i], o[(i + 1) % n]
        u, v = (bx - ax, by_ - ay), (cx - bx, cy - by_)
        lu, lv = math.hypot(*u) or 1, math.hypot(*v) or 1
        nx, ny = -u[1] / lu - v[1] / lv, u[0] / lu + v[0] / lv
        q = max((nx * nx + ny * ny) * .5, .35)
        out.append((bx + s * nx / q * by, by_ + s * ny / q * by))
    return out


def gooseneck(k, x, top, z=.02, out=.42, c=IRON):
    k.lathe([(0, 0), (.045, 0), (.045, .012), (.02, .02)], (x, top + .02, z - .02), c, (90, 0, 0), 14, fine=2)
    k.tube([(x, top + .02, z), (x, top + .16, z + .03), (x, top + .24, z + .14), (x, top + .22, z + out * .7), (x, top + .15, z + out * .88)], .011, c, 8)
    k.push((x, top + .15, z + out * .88), (28, 0, 0))
    k.lathe([(.020, .03), (.030, .0), (.085, -.055), (.115, -.075), (.112, -.078), (.080, -.056), (0, -.02)], (0, 0, 0), c, sides=20)
    k.ball(.034, (0, -.045, 0), glow("ffe0a8", 2.6), 10)
    k.pop()


def bulbs(k, o, z, every=.11, r=.017, color="ffd890"):
    way = 0.0
    n = len(o)
    if k.lod == 2:
        every *= 2.5
    for i in range(n):
        (ax, ay), (bx, by) = o[i], o[(i + 1) % n]
        long = math.hypot(bx - ax, by - ay)
        while way < long:
            t = way / long
            k.ball(r, (ax + (bx - ax) * t, ay + (by - ay) * t, z), glow(color, 2.0), 7 if k.lod == 0 else 4)
            way += every
        way -= long


#        id: (style, words, letters, [main, second, dark, white], ground, shape, what the blade is)
SIGNS = {
    "county_sheriff": ("board", ["COUNTY SHERIFF"], "caps", ["e0b850", "8a6a20", "1c2a22", "f2ead2"], "1c2a22", "notch", "picture"),
    "state_patrol": ("board", ["STATE PATROL"], "slab", ["d8dcd8", "1f3a5a", "14202c", "f2ead2"], "1f3a5a", "rect", "picture"),
    "gannet": ("cabinet", ["GANNET"], "swash", ["ff7a2f", "1f4a7a", "14202c", "f8f4ea"], "f4ecd8", "pill", "picture"),
    "ridgeline": ("cabinet", ["RIDGELINE"], "plain", ["3fa7ff", "8ad0ff", "0e1a28", "ffffff"], "10253c", "rect", "picture"),
    "volta": ("channel", ["OHMWAY"], "wide", ["4dffa0", "f0fff4", "0c1a14", "ffffff"], "12201a", "rect", "picture"),
    "otter": ("bulbs", ["OTTER WASH"], "comic", ["58c8e8", "8a5a34", "1a120c", "f4e8d4"], "174a5e", "crown", "picture"),
    "evergreen_tow": ("board", ["MOSSBACK TOWING"], "slab", ["ffc23d", "2f6a3a", "141a14", "f2ead2"], "182018", "ribbon", "picture"),
    "corner_stop": ("neon", ["CORNER STOP"], "", ["ffb347", "ff4a3a", "141414", "ffffff"], "241410", "point", "arrow"),
    "salt_and_iron": ("neon", ["SALT & IRON"], "", ["ff5a4a", "ffb060", "141414", "f4f0ff"], "181416", "rect", "down"),
    "the_bilge": ("neon", ["THE BILGE"], "", ["5ad1ff", "b87838", "10161a", "ffffff"], "101a20", "round", "picture"),
    "lucky_gull": ("neon", ["LUCKY GULL"], "", ["ffd84a", "50e070", "141414", "f4f4ff"], "14202a", "pill", "picture"),
    "low_tide": ("neon", ["LOW TIDE"], "", ["ffe8a0", "7affc4", "0c1414", "ffffff"], "0e1c20", "oval", "picture"),
    "brinehouse": ("board", ["BRINEHOUSE"], "slab", ["ff8a3c", "c84a20", "14202a", "f4ecd8"], "1c3444", "scoop", "picture"),
    "drizzle": ("channel", ["Drizzle", "COFFEE"], "script", ["8ac8e8", "e8d9b8", "24180f", "f4ecd8"], "2c1c12", "rect", "picture"),
    "second_cup": ("board", ["GRAYDAY COFFEE"], "round", ["c8e0d8", "8aa8a0", "22302e", "f4f4f0"], "3a4a4a", "round", "picture"),
    "pho_harbor": ("neon", ["PHO HARBOR"], "", ["ff4d5e", "ffb040", "181010", "fff0d0"], "241014", "rect", "picture"),
    "chowder": ("board", ["Nell's Chowder"], "script", ["c83a2c", "8a2418", "14283a", "f4ecd8"], "21425c", "arch", "picture"),
    "net_loft": ("board", ["NET LOFT SUPPLY"], "slab", ["e0562c", "f0ece0", "1c2c2c", "e8e4d4"], "2c4a48", "rect", "picture"),
    "fogline": ("neon", ["FOGLINE RECORDS"], "", ["d07aff", "60e0ff", "0c0a10", "ffffff"], "16101e", "round", "picture"),
    "pawnbroker": ("neon", ["HARBOR PAWN"], "", ["ffe14a", "ff5a3a", "141210", "ffffff"], "1c160c", "crown", "picture"),
    "moss_books": ("board", ["Moss & Page", "BOOKS"], "ital", ["7aa04c", "3a5a2a", "26301c", "f4ecd8"], "26381f", "arch", "picture"),
    "tackle": ("board", ["DUTCH'S TACKLE"], "tall", ["d8a040", "c0c8cc", "2a1c12", "f4ecd8"], "5a2a1c", "rect", "picture"),
    "raincheck": ("board", ["RAINCHECK", "OUTFITTERS"], "slab", ["e0b030", "a86a30", "1c2a3c", "a8d0e8"], "263c54", "notch", "picture"),
    "suds": ("neon", ["SUDS LAUNDRY"], "", ["6ab8ff", "ff80c0", "101418", "ffffff"], "10202e", "oval", "picture"),
    "smokes": ("neon", ["KELP ST. SMOKES"], "", ["6aff8a", "ff7a30", "101410", "fff8e8"], "101c14", "rect", "picture"),
    "hardware": ("board", ["TIMBER & TWINE"], "slab", ["a85a24", "d8b070", "2a1a10", "d0d4d4"], "wood", "rect", "picture"),
    "mariner_hotel": ("neon", ["HOTEL MARINER"], "", ["ff6a5a", "ffd890", "141012", "ffffff"], "1a1014", "crown", "down"),
    "alder_house": ("neon", ["THE ALDERMARK"], "", ["ffd9a0", "ff9a50", "141210", "ffffff"], "14241c", "scoop", "down"),
    "cannery_row": ("raw", ["COLDWATER PACKING CO"], "slab", ["b83a28", "c8c4b4", "20303a", "e8e0c8"], "d8cdb0", "rect", "picture"),
    "halberd": ("raw", ["HALBERD FREIGHT"], "tall", ["a82c24", "5a4a3a", "20242a", "c8ccd0"], "d8cdb0", "rect", "picture"),
    "osprey": ("raw", ["OSPREY COLD STORAGE"], "fat", ["3a8ac0", "7ab0d0", "1c3048", "f4f4f4"], "c8d4d8", "rect", "picture"),
    "rope_works": ("raw", ["SOUND ROPE WORKS"], "caps", ["5a3412", "9a6420", "2a2016", "f0e8d0"], "d8c8a0", "rect", "picture"),
    "cedar_federal": ("metal", ["CEDAR FEDERAL"], "serif", ["2f6a44", "6aa07a", "f0ece0", "ffffff"], "e8e4d8", "rect", "picture"),
    "northlight": ("channel", ["NORTHLIGHT MUTUAL"], "plain", ["c0d8f0", "6a9ad0", "0e1420", "ffffff"], "1a2434", "rect", "picture"),
    "tern_and_vale": ("metal", ["Tern & Vale", "ATTORNEYS AT LAW"], "old", ["b8903c", "8a6a24", "1a1a18", "f4ecd8"], "1c1f1e", "scoop", "picture"),
    # the chains: cabinets lit from inside and cut letters, the same all over town
    "jiffy_owl": ("cabinet", ["JIFFY OWL"], "o_fat", ["e8622a", "f2b431", "2a1a3e", "fff6e0"], "3b2358", "round", "picture"),
    "dapper_donut": ("cabinet", ["Dapper Donut"], "o_lob", ["d8407a", "b8783a", "2a1620", "fff4ea"], "fbe4d4", "pill", "picture"),
    "big_wedge": ("cabinet", ["BIG WEDGE PIZZA"], "o_block", ["ffc83a", "c8782a", "8a1a14", "fff2d8"], "a8241a", "point", "picture"),
    "burly_burger": ("bulbs", ["BURLY BURGER"], "o_slab", ["d8923a", "4a8a34", "3a1c10", "fff0d0"], "7a1c16", "crown", "picture"),
    "yardstick": ("cabinet", ["YARDSTICK SUBS"], "o_race", ["e0a83a", "3a9a4a", "14301c", "fff8e0"], "12552e", "rect", "picture"),
    "pillworth": ("channel", ["Pillworth", "PHARMACY"], "o_round", ["e8443a", "d8f0ea", "0c3a3a", "ffffff"], "106a66", "rect", "picture"),
    "foothills": ("channel", ["FOOTHILLS SHOES"], "o_black", ["f0a040", "8ac0d8", "20180f", "ffffff"], "2a3a44", "rect", "picture"),
    "circuit_barn": ("channel", ["CIRCUIT BARN"], "o_race", ["e83a30", "5ae0ff", "101418", "ffffff"], "14181e", "rect", "picture"),
    "critter_depot": ("cabinet", ["Critter Depot"], "o_round", ["ff8a2a", "3a78c8", "1a2a40", "ffffff"], "1f4f8f", "round", "picture"),
    "mattress_barge": ("cabinet", ["MATTRESS BARGE"], "o_tall", ["2a4a9a", "3aa0d8", "14203c", "ffffff"], "ffe23a", "rect", "picture"),
    "cork_barn": ("board", ["CORK BARN LIQUOR"], "o_rye", ["b8864a", "e8d0a0", "2a1810", "f4e6c4"], "5a2018", "arch", "picture"),
    "penguin_hut": ("cabinet", ["Penguin Hut"], "o_soft", ["ff8a30", "e84a5a", "182840", "ffffff"], "bfe8f8", "round", "picture"),
    "noodle_comet": ("neon", ["NOODLE COMET"], "", ["ff6a3a", "5ad8ff", "141018", "fff0c0"], "1a1430", "oval", "picture"),
    "drydock_inn": ("neon", ["DRYDOCK INN"], "", ["60e0c0", "ffc85a", "0e1818", "ffffff"], "10282c", "crown", "picture"),
    "patch_and_go": ("channel", ["Patch & Go", "URGENT CARE"], "o_round", ["e8403a", "f0f8ff", "14304a", "ffffff"], "1c5a8a", "rect", "picture"),
    "rowdys": ("bulbs", ["ROWDY'S ALE HOUSE"], "o_slab", ["e8b84a", "e8a030", "1c2618", "fff4d8"], "24442a", "scoop", "picture"),
}


def words(k, lines, font, w, h, at, mat, depth, face=None, bevel=0.0, res=2):
    """One line, or a big one over a small one. Gives back how wide it came out."""
    x, y, z = at
    wide = 0.0
    if len(lines) == 1:
        sets = [(lines[0], h, 0.0)]
    else:
        sets = [(lines[0], h * .80, h * .24), (lines[1], h * .30, -h * .62)]
    for i, (s, high, dy) in enumerate(sets):
        f = FONT[font if i == 0 else "slab" if font in ("script", "ital", "old") else font]
        if k.lod == 2:                                # flat and plain, as wide as the real ones
            real = long_of(k, [s], font if i == 0 else "slab", high) if i == 0 else 9.0
            q = k.text(s, high, (x, y + dy, z + depth + .003), face or mat, font=FONT["plain"], depth=0, width=min(w, real), res=1)
            wide = max(wide, q or 0)
            continue
        q = k.text(s, high, (x, y + dy, z + depth / 2), mat, font=f, depth=depth, bevel=bevel, width=w, res=res)
        if face:
            k.text(s, high, (x, y + dy, z + depth + .003), face, font=f, depth=.006, width=w, res=res)
        wide = max(wide, q or 0)
    return wide


def long_of(k, lines, font, h):
    from kit import letters
    if not font:
        return word_width(lines[0], h)
    big = letters(lines[0], FONT[font], .01, 0, "CENTER", 1)[2] * h * (1 if len(lines) == 1 else .80)
    small = letters(lines[1], FONT["slab" if font in ("script", "ital", "old") else font], .01, 0, "CENTER", 1)[2] * h * .30 if len(lines) > 1 else 0
    return max(big, small)


def front(k, name):
    style, lines, font, col, ground, shape, _ = SIGNS[name]
    h = {"neon": .36, "channel": .50, "metal": .34}.get(style, .40)
    if len(lines) > 1:
        h *= 1.30
    size = .80 if style != "metal" else .62
    text = long_of(k, lines, font, h)
    if text > 5.6:
        h *= 5.6 / text
        text = 5.6
    gap = .22
    w = text + size + gap + .55 + (.35 if shape in ("pill", "oval", "ribbon", "point") else 0)
    w = max(w, 2.6)
    tall = .92
    px = -(text + gap) / 2 - (.06 if shape == "point" else 0)
    tx = px + size / 2 + gap + text / 2
    o = outline(shape, w, tall)
    if style == "neon":
        k.cut(o, .14, (0, 0, .07), PAINT.of(ground), bevel=.010)
        k.cut(inset(o, .030), .006, (0, 0, .143), PAINT.of(ground).shade(1.5))
        stroke(k, inset(o, .060), .172, .011, col[1], close=True)
        neon(k, lines[0], h, (tx, -.07 if shape == "crown" else 0, .190), col[0], ghost=PAINT.of(col[0]).shade(.40))
        picture(k, name, size * (.78 if shape == "crown" else .90), (px, -.05 if shape == "crown" else 0, .146), col, "neon")
        k.box((.30, .14, .10), (w / 2 - .45, -tall / 2 - .05, .06), IRON, bevel=.01, fine=2)
        for s in (-1, 1):
            k.tube([(s * w * .3, tall / 2 - .02, .05), (s * w * .3, tall / 2 + .14, .05), (s * w * .3, tall / 2 + .16, 0)], .012, IRON, 6, fine=2)
    elif style == "channel":
        k.box((text + size + gap + .1, .10, .10), (0, -.10, .05), PAINT.of(ground), bevel=.006)
        k.box((text + size + gap + .1, .05, .06), (0, .16, .03), PAINT.of(ground), bevel=.006, fine=2)
        words(k, lines, font, text * 1.01, h, (tx, 0, .10), PAINT.of(col[2]), .11, glow(col[0] if name != "drizzle" else col[1], 1.5))
        k.push((px, 0, .10))
        k.cut(ci(0, 0, size * .56, n=32), .10, (0, 0, .05), PAINT.of(col[2]), bevel=.006)
        k.cut(ci(0, 0, size * .53, n=32), .006, (0, 0, .103), glow(ground, .8) if name != "drizzle" else glow("3a5a70", .9))
        k.pop()
        picture(k, name, size * .90, (px, 0, .196), col, "glow")
    elif style == "cabinet":
        k.cut(o, .22, (0, 0, .11), STEEL.of("3a3d40"), bevel=.012)
        k.cut(inset(o, .035), .006, (0, 0, .222), glow(ground, .95))
        k.cut(inset(o, .035), .001, (0, 0, .2195), glow(ground, .95), fine=2)
        for q, c in enumerate((col[0], col[1])):      # a stripe or two along the bottom
            k.box((w * (.80 if shape == "pill" else .90), .030, .004), (0, -tall / 2 + .085 + q * .042, .2262), glow(c, .8), bevel=0)
        words(k, lines, font, text * 1.01, h, (tx, .05, .224), glow(col[0], 1.1), .012)
        picture(k, name, size * .86, (px, .035, .220), col, "glow")
    elif style in ("board", "bulbs"):
        if ground == "wood":
            for i in range(4):
                k.box((w + k.r.uniform(-.05, .05), tall / 4 - .006, .045), (0, -tall / 2 + tall / 4 * (i + .5), .045), WOOD.of("8a5a30").shade(k.r.uniform(.8, 1.15)), bevel=.004)
            for s in (-1, 1):
                k.box((.07, tall + .06, .03), (s * (w / 2 - .22), 0, .015), IRON, bevel=.004)
            z = .068
            if k.lod < 2:                             # wound with twine
                for s in (-1, 1):
                    for i in range(5):
                        k.tube([(s * (w / 2 - .10) + i * .013 * s, -tall / 2 - .01, .07), (s * (w / 2 - .10) + i * .013 * s, tall / 2 + .01, .07)], .006, Mat("rawwood", "d8b070"), 5, fine=2)
        else:
            k.cut(o, .05, (0, 0, .045), PAINT.of(ground), bevel=.006)
            for s in (-.32, .32):
                k.box((w * .8, .05, .03), (0, s * tall, .012), IRON, bevel=.004, fine=2)
            r = inset(o, .045)                        # molding
            k.tube([(x, y, .072) for x, y in r], .014, GOLD if style == "board" else CHROME, 6, close=True)
            k.tube([(x, y, .070) for x, y in inset(o, .075)], .005, PAINT.of(col[0]), 4, close=True, fine=2)
            z = .070
        lift = .0 if shape != "crown" else -.05
        words(k, lines, font, text * 1.01, h, (tx, lift, z), GOLD if name in ("county_sheriff", "moss_books", "chowder") else PAINT.of(col[3] if name not in ("evergreen_tow",) else col[0]), .030, bevel=.004)
        picture(k, name, size * .92, (px, lift * .3, z - .004), col, "")
        if style == "bulbs":
            bulbs(k, inset(o, .045), .092)
        else:
            many = 2 if w < 3.6 else 3 if w < 5.2 else 4
            for i in range(many):
                gooseneck(k, w * ((i + .5) / many - .5), tall / 2 + (.05 if shape == "arch" else 0) - .04, .04)
    elif style == "raw":                              # painted on planks or tin, long ago
        for i in range(5):
            k.box((w + k.r.uniform(-.06, .06), tall / 5 - .008, .035), (0, -tall / 2 + tall / 5 * (i + .5), .055), Mat("rawwood", ground).shade(k.r.uniform(.82, 1.08)), (0, 0, k.r.uniform(-.12, .12)), bevel=.003)
        for i in range(4):
            x = w * ((i + .5) / 4 - .5)
            k.box((.09, tall + .10, .035), (x, 0, .018), Mat("rawwood", ground).shade(.7), bevel=.003)
            for j in range(5):
                k.cyl(.008, .004, (x, -tall / 2 + tall / 5 * (j + .5), .074), Mat("rust", "8a5a3a"), (90, 0, 0), sides=6, bevel=0, fine=1)
        words(k, lines, font, text * 1.01, h, (tx, 0, .0725), PAINT.of(col[2]), .003)
        picture(k, name, size * .92, (px, 0, .064), col, "")
        for i in range(2):
            gooseneck(k, w * (i - .5) * .6, tall / 2 - .04, .06, .50)
    else:                                             # a bank, a lawyer: cut metal on a slab
        k.cut(o, .04, (0, 0, .05), PAINT.of(ground) if name != "cedar_federal" else Mat("stone", ground), bevel=.008)
        k.tube([(x, y, .072) for x, y in inset(o, .05)], .006, GOLD, 5, close=True)
        for x in (-w / 2 + .10, w / 2 - .10):
            for y in (-tall / 2 + .12, tall / 2 - .12):
                k.cyl(.016, .012, (x, y, .076), GOLD, (90, 0, 0), sides=12, fine=2)
        words(k, lines, font, text * 1.01, h, (tx, 0, .085), GOLD if name != "cedar_federal" else PAINT.of(col[0]), .022, bevel=.003)
        picture(k, name, size, (px, 0, .066), col, "")
        k.box((w * .9, .04, .05), (0, tall / 2 + .05, .06), Mat("chrome", "3a3a3c"), bevel=.005)
        k.box((w * .88, .004, .03), (0, tall / 2 + .029, .07), glow("ffe8c0", 1.8), bevel=0)


def blade(k, name):
    style, lines, font, col, ground, shape, kind = SIGNS[name]
    lit = {"neon": "neon", "channel": "glow", "cabinet": "glow"}.get(style, "")
    body = PAINT.of(ground) if ground != "wood" else WOOD.of("8a5a30")
    if style == "raw":
        body = Mat("rawwood", ground)
    elif name == "cedar_federal":
        body = Mat("stone", ground)
    if kind == "down":                                # letters one under the other, the picture on top
        s = " ".join(lines)
        s = {"HOTEL MARINER": "HOTEL", "THE ALDERMARK": "HOTEL"}.get(s, s.replace(" ", ""))
        s = "SALT&IRON" if name == "salt_and_iron" else s
        high = 1.95 / len(s) / 1.0 if len(s) > 6 else .36
        long = len(s) * high * 1.22
        tall, wide = long + .95, .72
        o = [(-wide / 2, -tall / 2 + .12), (-wide / 2 + .12, -tall / 2), (wide / 2 - .12, -tall / 2), (wide / 2, -tall / 2 + .12), (wide / 2, tall / 2 - .20)] + ci(0, tall / 2 - .20, wide / 2, 20, 160, 7, .72) + [(-wide / 2, tall / 2 - .20)]
        cz = .10 + wide / 2
        k.push((0, 0, cz), (0, 90, 0))
        k.cut(o, .20, (0, 0, 0), body, bevel=.012)
        k.pop()
        for side in (90, -90):
            k.push((0, 0, cz), (0, side, 0))
            stroke(k, inset(o, .05), .125, .011, col[1], close=True)
            neon(k, s, high, (0, -.33, .135), col[0], ghost=PAINT.of(col[0]).shade(.4), down=True)
            picture(k, name, .50, (0, tall / 2 - .45, .10), col, "neon")
            k.pop()
        for y in (-tall / 2 + .35, tall / 2 - .35):
            k.box((.05, .06, .14), (0, y, .06), IRON, bevel=.006)
            k.box((.16, .16, .012), (0, y, .006), IRON, bevel=.003, fine=2)
        return
    if kind == "arrow":                               # bulbs down the arrow, pointing at the door
        cz = .52
        o = [(-.40, .75), (.40, .75), (.40, .02), (.12, .02), (.12, -.38), (.32, -.38), (0, -.78), (-.32, -.38), (-.12, -.38), (-.12, .02), (-.40, .02)]
        k.push((0, 0, cz), (0, 90, 0))
        k.cut(o, .16, (0, 0, 0), PAINT.of("a82418"), bevel=.010)
        k.pop()
        for side in (90, -90):
            k.push((0, 0, cz), (0, side, 0))
            k.cut(inset(o, .045), .004, (0, 0, .082), PAINT.of(ground))
            bulbs(k, inset(o, .022), .088, .085, .014)
            neon(k, "CORNER", .115, (0, .56, .105), col[0], ghost=None)
            neon(k, "STOP", .20, (0, .28, .105), col[1], ghost=None)
            k.text("OPEN LATE", .055, (0, .09, .086), glow(col[3], 1.0), font=FONT["fat"], depth=.004, fine=2)
            k.pop()
        k.tube([(0, .55, 0), (0, .55, .14)], .02, IRON, 8)
        k.tube([(0, .25, 0), (0, .25, .14)], .02, IRON, 8)
        return
    size = .84
    label = lines[0].split()[-1] if len(lines[0]) > 11 else lines[0]
    label = {"mariner_hotel": "HOTEL", "evergreen_tow": "TOWING", "smokes": "SMOKES", "fogline": "RECORDS", "pawnbroker": "PAWN", "tackle": "BAIT & TACKLE", "suds": "LAUNDRY", "second_cup": "COFFEE", "drizzle": "COFFEE", "moss_books": "BOOKS", "chowder": "Chowder",
             "hardware": "TOOLS & TWINE", "net_loft": "SUPPLY", "cannery_row": "COLDWATER", "halberd": "FREIGHT", "osprey": "COLD STORAGE", "rope_works": "ROPE & NET", "northlight": "NORTHLIGHT", "tern_and_vale": "Law Office", "cedar_federal": "CEDAR FEDERAL",
             "county_sheriff": "SHERIFF", "state_patrol": "PATROL", "otter": "OTTER WASH", "raincheck": "RAINCHECK", "brinehouse": "BRINEHOUSE", "ridgeline": "RIDGELINE", "jiffy_owl": "OPEN 24 HRS", "dapper_donut": "DONUTS", "big_wedge": "BY THE SLICE", "burly_burger": "BURGERS", "yardstick": "SUBS",
             "pillworth": "PHARMACY", "foothills": "SHOES", "circuit_barn": "RADIO & TV", "critter_depot": "PETS", "mattress_barge": "BEDS", "cork_barn": "LIQUOR", "penguin_hut": "ICE CREAM", "noodle_comet": "NOODLES", "drydock_inn": "VACANCY",
             "patch_and_go": "CLINIC", "rowdys": "BEER"}.get(name, label)
    round_ = name in ("gannet", "volta", "net_loft", "fogline", "cedar_federal", "drizzle", "suds", "low_tide", "otter", "second_cup", "northlight", "the_bilge")
    cz = .10 + .45
    top = .16
    o = ci(0, top, .47, n=32) if round_ else [(x, y + top) for x, y in outline("scoop" if style in ("board", "metal") else "round", .90, .96)]
    plate = outline("rect" if style in ("raw", "cabinet", "channel") else "notch", .90, .20)
    py = top - .47 - .16
    thick = .14 if lit else .045
    k.push((0, 0, cz), (0, 90, 0))
    k.cut(o, thick, (0, 0, 0), body if style != "cabinet" else STEEL.of("3a3d40"), bevel=.008)
    k.cut([(x, y + py) for x, y in plate], thick * .8, (0, 0, 0), body if style != "cabinet" else STEEL.of("3a3d40"), bevel=.006)
    k.pop()
    for side in (90, -90):
        k.push((0, 0, cz), (0, side, 0))
        z = thick / 2
        if style in ("cabinet", "channel"):
            k.cut(inset(o, .025), .005, (0, 0, z + .001), glow(ground, .9))
            k.cut(inset([(x, y + py) for x, y in plate], .015), .005, (0, 0, z * .8 + .001), glow(ground, .9))
        elif lit == "neon":
            stroke(k, inset(o, .035), z + .030, .009, col[1], close=True)
        else:
            k.tube([(x, y, z) for x, y in inset(o, .030)], .009, GOLD if style != "raw" else PAINT.of(col[2]), 5, close=True)
        picture(k, name, size * (.82 if round_ else .88), (0, top, z), col, lit)
        if lit == "neon":
            word = label
            hi = min(.115, .74 / max(word_width(word, 1.0), .1))
            neon(k, word, hi, (0, py, z + .020), col[0], r=.0065)
        else:
            m = glow(col[0], 1.2) if lit else PAINT.of(col[3]) if style in ("board", "bulbs") else GOLD if name == "tern_and_vale" else PAINT.of(col[2] if name != "cedar_federal" else col[0])
            k.text(label, .105, (0, py, z * .8 + .008), m, font=FONT[font if k.lod < 2 else "plain"], depth=.010 if k.lod < 2 else 0, width=.78, res=2)
        k.pop()
    # What it hangs from.
    y = top + .56
    if lit:
        for yy in (top + .20, py):
            k.tube([(0, yy, 0), (0, yy, .14)], .020, IRON, 8)
            k.box((.12, .12, .012), (0, yy, .006), IRON, bevel=.003)
    else:
        k.tube([(0, y, 0), (0, y, 1.0)], .013, IRON, 8)
        k.ball(.024, (0, y, 1.01), IRON, 10)
        k.box((.07, .60, .012), (0, y - .14, .006), IRON, bevel=.003)
        k.tube([(0, y - .40, .02), (0, y - .30, .06), (0, y - .16, .05), (0, y - .02, .16)], .009, IRON, 6)
        pts = [(math.cos(a) * r, math.sin(a) * r) for a, r in [(i * .55, .085 - i * .0055) for i in range(14)]]
        k.tube([(0, y + .10 + b, .14 + a) for a, b in pts], .007, IRON, 5, fine=2)
        for q in (cz - .32, cz + .32):
            for i in range(3):
                k.tube([(0, y - i * .028, q), (0, y - .03 - i * .028, q)], .006, IRON, 5, fine=0 if i == 1 else 2)
            k.tube([(0, y, q), (0, top + .45 - (.12 if round_ else 0), q)], .004, IRON, 4)
    if name in ("cannery_row", "osprey", "halberd") or not lit:
        k.tube([(0, y + .02, .62), (.0, y + .10, .62)], .008, IRON, 5, fine=2)


def _sign(name):
    @model("signs", name, 2)
    def one(k, n):
        front(k, name) if n == 0 else blade(k, name)


for _n in SIGNS:
    _sign(_n)
