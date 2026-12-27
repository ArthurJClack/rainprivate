"""What hangs on walls in groups: frames that were collected over years, one big canvas, plates, records, hats. Middle of the back at the origin."""
import math

from kit import CARD, CERAMIC, CHROME, FABRIC, PAINT, PAPER, PLASTIC, WOOD, Mat
from . import model
from .rough import WHITE
from .tools import BRASS, TAU, rod

BLACK = PAINT.of("17181a")
GILT = Mat("chrome", "a8823c")
FRAMES = [WOOD.of("3a2214"), WOOD.of("8a5a30"), BLACK, WHITE, GILT, WOOD.of("c8a070")]


def frame(k, x, y, w, h, name, mat, mount=.0, tilt=0.0, thick=.022, deep=.020, fine=0):
    """w, h: of the picture with its mount."""
    k.push((x, y, 0), (0, 0, tilt))
    for s in (-1, 1):
        k.box((w + thick * 2, thick, deep), (0, s * (h / 2 + thick / 2), deep / 2), mat, bevel=.003, fine=fine)
        k.box((thick, h, deep), (s * (w / 2 + thick / 2), 0, deep / 2), mat, bevel=.003, fine=fine)
    if mount:
        k.box((w, h, .004), (0, 0, .004), PAPER, bevel=0, fine=fine)
    k.pane(w - mount * 2, h - mount * 2, (0, 0, .0068), name, gloss=.45, fine=fine)
    k.pop()


@model("furniture", "gallery", 8)
def gallery(k, n):
    """Family, sea, old records, a collector's, covers, maps and papers, plates, hats."""
    r = k.r
    pic = lambda *names: names[r.randrange(len(names))]
    if n == 0:                         # the family over the years
        for x, y, w, h, p in ((-.42, .10, .20, .26, "photo"), (-.42, -.20, .24, .18, "art_0"), (-.10, .02, .30, .40, "photo"), (.20, .20, .16, .20, "photo"),
                              (.21, -.10, .20, .26, "photo"), (.50, .06, .26, .20, "art_8"), (.50, -.20, .18, .22, "photo"), (-.10, -.32, .20, .15, "diploma")):
            frame(k, x, y, w, h, p, FRAMES[r.randrange(6)], .022, r.uniform(-1.6, 1.6))
    elif n == 1:                       # salt water
        frame(k, -.30, .03, .60, .44, "art_2", WOOD.of("3a2214"), 0, .6, .040, .028)
        frame(k, .24, .17, .34, .25, "art_1", GILT, .02, -.8)
        frame(k, .24, -.16, .32, .24, "map", BLACK, .02)
        k.push((.60, .0, 0), (0, 0, 0))                                   # a ship's wheel of brass
        k.tube([(math.cos(TAU * i / 22) * .13, math.sin(TAU * i / 22) * .13, .016) for i in range(22)], .011, WOOD.of("6a4022"), 7, close=True)
        for i in range(4):
            a = TAU * i / 8
            rod(k, (-math.cos(a) * .19, -math.sin(a) * .19, .016), (math.cos(a) * .19, math.sin(a) * .19, .016), .0075, WOOD.of("6a4022"), 7)
        k.cyl(.030, .022, (0, 0, .020), BRASS, (90, 0, 0), sides=16)
        k.pop()
    elif n == 2:                       # sleeves in a grid, two with the record out
        for i in range(8):
            x, y = (i % 4 - 1.5) * .345, (.5 - i // 4) * .345
            frame(k, x, y, .30, .30, "record_%d" % ((i * 7 + 3) % 20), BLACK, 0, 0, .010, .016)
    elif n == 3:                       # one big one, small ones round it
        frame(k, 0, .02, .74, .56, "art_6", WHITE, .05, 0, .020, .030)
        for x, y, p in ((-.52, .20, "card_tern"), (-.52, -.02, "card_cedar"), (-.52, -.24, "card_north"), (.53, .16, "poster_3"), (.53, -.17, "poster_8")):
            w, h = (.28, .17) if p.startswith("card") else (.22, .30)
            frame(k, x, y, w, h, p, FRAMES[(0, 1, 2)[r.randrange(3)]], .018)
    elif n == 4:                       # posters behind glass
        for i, x in enumerate((-.56, 0, .56)):
            frame(k, x, 0, .46, .69, "poster_%d" % ((i * 5 + 1) % 12), BLACK, 0, 0, .020, .022)
    elif n == 5:                       # an office: licenses, the bay, the first dollar
        frame(k, -.42, .10, .36, .28, "diploma", WOOD.of("3a2214"), .025)
        frame(k, -.42, -.20, .30, .23, "diploma", BLACK, .02)
        frame(k, .05, .0, .46, .345, "map", WOOD.of("8a5a30"), .025)
        frame(k, .46, .13, .22, .11, "bill_1", GILT, .012)
        frame(k, .46, -.10, .20, .26, "photo", BLACK, .02)
    elif n == 6:                       # plates nobody eats from
        for i in range(9):
            a = i * 2.39996
            q = .085 + .135 * math.sqrt(i)
            x, y, s = math.cos(a) * q * 1.35, math.sin(a) * q * .85, r.uniform(.062, .098)
            m = CERAMIC.of(("eeeee8", "9ab8c8", "c8d4b8", "e0c0a0", "3a5a7a")[i % 5])
            k.push((x, y, 0), (90, 0, 0))
            k.lathe([(0, .012), (s * .58, .013), (s * .66, .017), (s, .026), (s * .99, .022), (s * .6, .004), (0, .004)], (0, 0, 0), m, sides=24)
            k.lathe([(s * .74, .0205), (s * .78, .0225), (s * .82, .0232)], (0, .0004, 0), Mat("ceramic", ("2a4a78", "a83a2a", "c89030")[i % 3]), sides=24, fine=1)
            k.pop()
    else:                              # caps on pegs
        k.box((1.30, .085, .018), (0, .12, .009), WOOD.of("6a4022"), bevel=.004)
        for i in range(6):
            x = -.55 + i * .22
            rod(k, (x, .12, .016), (x, .128, .085), .008, WOOD.of("8a5a30"), 8)
            if i == 3:
                continue
            c = FABRIC.of(("2a3a5a", "7a2a22", "3a4a34", "26272a", "a08040", "c8c0b0")[i])
            k.push((x, .085, .075), (68, r.uniform(-14, 14), 0))
            k.lathe([(.088, 0), (.090, .03), (.076, .075), (.040, .105), (0, .112)], (0, 0, 0), c, sides=20)
            k.box((.13, .006, .085), (0, .004, .115), c.shade(.75), (6, 0, 0), bevel=.003)
            k.pop()


@model("furniture", "canvas_big", 9)
def canvas_big(k, n):
    """One painting (tools/textures/paintings.py) that has the wall to itself: framed, bare, in three parts, behind glass."""
    name = "art_%d" % (0, 1, 4, 5, 6, 2, 3, 7, 11)[n]
    w, h = 1.46, 1.09
    if n in (3, 4, 7):                 # stretched, no frame
        k.box((w, h, .036), (0, 0, .018), PAPER, bevel=.004)
        k.pane(w, h, (0, 0, .0366), name, gloss=.08)
    elif n == 6:
        for i in range(3):
            x = (i - 1) * .52
            k.box((.485, 1.09, .034), (x, 0, .017), PAPER, bevel=.004)
            k.pane(.485, 1.09, (x, 0, .0346), name, gloss=.08, crop=(i / 3 + .003, 0, (i + 1) / 3 - .003, 1))
    elif n == 5:
        frame(k, 0, 0, w, h, name, BLACK, .09, 0, .026, .030)
    else:
        m = (GILT, WOOD.of("3a2214"), WOOD.of("8a5a30"), GILT)[n % 4]
        frame(k, 0, 0, w, h, name, m, 0, 0, .070, .042)
        for s in (-1, 1):              # the inner lip
            k.box((w, .012, .048), (0, s * (h / 2 - .006), .024), m.shade(1.35), bevel=.002, fine=1)
            k.box((.012, h, .048), (s * (w / 2 - .006), 0, .024), m.shade(1.35), bevel=.002, fine=1)
        k.box((.16, .022, .003), (0, -h / 2 - .036, .043), BRASS, bevel=.001, fine=1)


@model("furniture", "art_frame", 12)
def art_frame(k, n):
    """All twelve of them, the size people buy."""
    w = (.72, .84, .62)[n % 3]
    m = (GILT, WOOD.of("3a2214"), BLACK, WOOD.of("8a5a30"), WHITE, WOOD.of("c8a070"))[(n * 5 + 2) % 6]
    mount = .055 if n % 3 == 2 else 0
    frame(k, 0, 0, w + mount * 2, w * .747 + mount * 2, "art_%d" % n, m, mount, (0, .7, 0, -.9)[n % 4], (.040, .028, .020)[n % 3], .026)
