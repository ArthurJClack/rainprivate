"""Behind counters and behind bars: the pharmacy, the pawn shop, the walk-in, closets, and the rooms at the precinct.
Furniture like in shops.py: front = +z, the floor at y = 0; what hangs on a wall has the wall at z = 0 behind it."""
import math

from kit import CARD, CAST, CHROME, CONCRETE, FABRIC, GLASS, LEATHER, PAINT, PAPER, PLASTIC, RAW, RUBBER, RUST, STEEL, WOOD, ZINC, Mat, glow
from .guns import HOLE
from .inside import GRAY, MAPLE, SHOES
from .outside import OLD, YELLOW
from .rough import WHITE
from .shops import BLACK, RED, VINYL, f_
from .things import shoe
from .tools import BRASS, HEAVY, SANS, TAU, rod

HAND = "C:/Windows/Fonts/segoeprb.ttf"
AMBER = Mat("chrome", "b0601a")
JAIL = PAINT.of("b8bfae")
COPPER = PAINT.of("a86840")
CLOTHES = ("2a3a52", "7a2a28", "d8d2c0", "3a4a38", "1c1c20", "8a6a42", "54708a", "b8a070", "5a3a52", "a8a8a4")


def hanger(k, x, y, z, mat=STEEL, fine=1):
    """On a rail that runs along x."""
    k.tube([(x, y + .035, z - .012), (x, y + .050, z), (x, y + .035, z + .014), (x, y + .010, z), (x, y - .015, z)], .0022, mat, 4, fine=fine)
    k.tube([(x, y - .015, z), (x, y - .075, z + .20), (x, y - .085, z), (x, y - .075, z - .20)], .0028, mat, 4, close=True, fine=fine)


def garment(k, x, y, z, c, kind, thick=.045):
    """A shirt, a coat, a dress or trousers over a hanger, seen from its side and from the front of the rail."""
    m = FABRIC.of(c)
    l = {"shirt": .62, "coat": 1.02, "dress": 1.10, "pants": .60}[kind]
    if kind == "pants":
        for q, dz in ((-1, .012), (1, -.010)):                    # folded over the bar, one leg down each side
            k.push((x + q * thick * .34, y - .075, z + dz), (0, 0, q * 2.0))
            k.box((thick * .55, l * (.98 if q > 0 else .92), .215), (0, -l * .48, 0), m.shade(1.0 if q > 0 else .9), bevel=.010, taper=(0, 0))
            k.box((thick * .60, .012, .218), (0, -l * (.95 if q > 0 else .89), 0), m.shade(.72), bevel=.003, fine=1)
            k.box((.003, l * .9, .004), (q * thick * .28, -l * .46, .02), m.shade(.75), bevel=0, fine=1)
            k.pop()
        k.tube([(x, y - .072, z - .11), (x, y - .072, z + .11)], thick * .48, m, 8)
        return
    n = 7 if k.lod == 0 else 4 if k.lod == 1 else 2
    rings = []
    for i in range(n + 1):
        t = i / n
        w = .10 + .13 * min(t * 8, 1) + (.05 * t if kind != "shirt" else .0) + (.05 * max(t - .5, 0) if kind == "dress" else 0)
        d = thick * (.45 + .35 * min(t * 5, 1) + .25 * t)
        yy = y - .045 - .055 * min(t * 6, 1) - (l - .06) * t
        q = 12 if k.lod == 0 else 8 if k.lod == 1 else 4
        rings.append([(x + math.cos(TAU * j / q) * d * (1 + .22 * math.sin(j * 2.6 + i * .7) * t), yy + .008 * math.sin(j * 1.9) * (i == n), z + math.sin(TAU * j / q) * w) for j in range(q)])
    k.loft(rings, m)
    for s in (-1, 1):                                             # sleeves hang down both ends
        if kind != "dress":
            sl = .56 if kind == "coat" else .50 if k.r.random() < .6 else .20
            k.tube([(x, y - .085, z + s * .19), (x + .004, y - .16, z + s * .245), (x - .003, y - .10 - sl * .6, z + s * .262), (x + .004, y - .10 - sl, z + s * .250)], [thick * .75, thick * .95, thick * .80, thick * .70], m.shade(.93), 7, flat=1.0)
    if kind == "coat":
        k.tube([(x, y - .030, z - .055), (x + thick * .5, y - .055, z), (x, y - .030, z + .055)], .022, m.shade(.75), 6, fine=1)
    k.box((.002, .045, .026), (x + thick * .60, y - .14, z + .18), WHITE, (0, 0, 8), bevel=0, fine=2)


# ------------------------------------------------------------------------------------------------- pills, and things in pawn
@f_("pharmacy_counter", 1)
def pharmacy_counter(k, n):
    """Pick up on the left, consultation on the right, the shelves with everybody's names behind."""
    w = 2.6
    k.box((w, .96, .55), (0, .50, 0), MAPLE, bevel=.006)
    k.box((w - .04, .08, .50), (0, .04, 0), HOLE, bevel=0)
    k.box((w + .06, .045, .66), (0, 1.0, .02), PAINT.of("dfe4e2"), bevel=.010)
    for i in range(5):
        k.box((.012, .80, .008), (-w / 2 + .26 + i * .52, .52, .277), HOLE, bevel=0, fine=2)
    for s, t in ((-1, "PICK UP"), (1, "CONSULTATION")):          # panes with a slot, signs above
        k.box((.95, .62, .010), (s * .72, 1.42, .16), GLASS, bevel=0)
        for q in (-1, 1):
            k.box((.030, 1.05, .035), (s * .72 + q * .49, 1.545, .16), CHROME, bevel=.004)
        k.box((1.02, .17, .05), (s * .72, 1.985, .16), PAINT.of("1f6a5a"), bevel=.006)
        k.text(t, .072, (s * .72, 1.985, .1865), WHITE, font=HEAVY, depth=0, width=.92)
    k.box((.30, .58, .012), (0, 1.60, .16), WHITE, bevel=.004)
    k.pane(.26, .11, (0, 1.80, .168), "rx")
    k.text("ASK US", .032, (0, 1.68, .1675), RED, font=HEAVY, depth=0, fine=1)
    k.text("about your", .022, (0, 1.63, .1675), BLACK, font=SANS, depth=0, fine=1)
    k.text("other pills", .022, (0, 1.595, .1675), BLACK, font=SANS, depth=0, fine=1)
    k.text("NO CASH", .026, (0, 1.50, .1675), BLACK, font=HEAVY, depth=0, fine=1)
    k.text("ON PREMISES", .021, (0, 1.46, .1675), BLACK, font=HEAVY, depth=0, fine=1)
    k.push((-.98, 1.025, .06))                                    # bags with receipts stapled to them
    for i in range(5):
        x = i * .115
        h = k.r.uniform(.15, .20)
        k.box((.095, h, .052), (x, h / 2, 0), PAPER.of("f0eee6"), (0, k.r.uniform(-9, 9), 0), bevel=.003, taper=(0, .75))
        k.pane(.060, h * .55, (x, h * .50, .029), "receipt", (0, 0, k.r.uniform(-4, 4)), fine=1)
    k.pop()
    k.push((.62, 1.023, .02))                                     # the tray where they get counted
    k.box((.24, .010, .17), (0, .005, 0), PLASTIC.of("2a7a9a"), bevel=.003)
    for s in (-1, 1):
        k.box((.24, .018, .006), (0, .012, s * .083), PLASTIC.of("2a7a9a"), bevel=.002)
    for i in range(26):
        k.ball(.0052, (k.r.uniform(-.09, .05), .014, k.r.uniform(-.06, .06)), WHITE if i % 3 else RED, 6, squash=(1, .55, 1), fine=1 if i % 2 else 0)
    k.box((.004, .010, .15), (.075, .017, 0), STEEL, (0, 20, 0), bevel=0)
    for i in range(4):
        x = .20 + (i % 2) * .055
        z = -.05 + (i // 2) * .07
        k.lathe([(0, 0), (.020, 0), (.020, .058), (.017, .060)], (x, 0, z), AMBER, sides=14)
        k.lathe([(.022, 0), (.022, .014), (0, .015)], (x, .060, z), WHITE, sides=14)
        k.box((.030, .028, .002), (x, .030, z + .0195), WHITE, bevel=0, fine=1)
    k.pop()
    k.box((.26, .30, .045), (1.05, 1.19, -.10), BLACK, (-10, 0, 0), bevel=.006)
    k.box((.20, .015, .14), (1.05, 1.03, -.10), BLACK, bevel=.003)
    k.lathe([(0, 0), (.05, 0), (.028, .02), (.030, .03)], (-.18, 1.023, .12), CHROME, sides=16)      # the bell
    k.ball(.036, (-.18, 1.045, .12), CHROME, 14, half=True)


@f_("pharmacy_shelf", 1)
def pharmacy_shelf(k, n):
    """Bins with letters, white bottles, and boxes with long names."""
    w, h, d = 1.3, 2.1, .34
    for s in (-1, 1):
        k.box((.025, h, d), (s * w / 2, h / 2, 0), WHITE, bevel=.003)
    k.box((w, h, .010), (0, h / 2, -d / 2), WHITE.shade(.92), bevel=0)
    names = ("VERAMOX", "SOLPERIL", "NODREX", "LANTHIA", "CALMORA", "DUROPAX", "TIDALIN", "OXALEVE", "RENVIRA", "MELOTRA")
    for r in range(7):
        y = .08 + r * .29
        k.box((w - .03, .018, d), (0, y, 0), WHITE, bevel=.002)
        k.box((w - .03, .026, .004), (0, y - .002, d / 2), PAINT.of("1f6a5a"), bevel=0, fine=1)
        x = -w / 2 + .05
        if r in (2, 3):                                           # everybody's name
            for i in range(9):
                xx = -w / 2 + .075 + i * .1435
                k.box((.132, .13, .24), (xx, y + .075, .03), PLASTIC.of("3a6a9a" if r == 2 else "c8ccc8"), bevel=.004, taper=(.04, .02))
                k.box((.05, .05, .002), (xx, y + .080, .155), WHITE, bevel=0, fine=1)
                k.text("ABCDEFGHIJKLMNOPRS"[(r - 2) * 9 + i], .030, (xx, y + .080, .157), BLACK, font=HEAVY, depth=0, fine=1)
                for q in range(2):
                    k.box((.035, .10, .06), (xx - .028 + q * .05, y + .15, .02 - q * .05), PAPER.of("f0eee6"), (0, 0, k.r.uniform(-10, 10)), bevel=.002, fine=1)
            continue
        while x < w / 2 - .07:
            i = int(k.r.uniform(0, 9.99))
            if (r + int(x * 9)) % 3:
                bw, bh = k.r.choice(((.052, .10), (.060, .12), (.044, .085)))
                for q in range(2 if x < w / 2 - .16 else 1):
                    k.lathe([(0, 0), (bw / 2, 0), (bw / 2, bh * .8), (bw * .36, bh * .88)], (x + bw / 2, y + .009, .08), WHITE.shade(.98), sides=12)
                    k.lathe([(bw * .40, 0), (bw * .40, bh * .16), (0, bh * .17)], (x + bw / 2, y + .009 + bh * .88, .08), PLASTIC.of(("e8e8e4", "2a5a9a", "b83028")[i % 3]), sides=12)
                    k.lathe([(bw * .507, bh * .15), (bw * .507, bh * .65)], (x + bw / 2, y + .009, .08), PAINT.of(("d87a2a", "2f7a8a", "6a4a8a", "3a8a4a")[i % 4]), sides=12, fine=1)
                    x += bw + .008
            else:
                bw, bh = .11, k.r.uniform(.055, .08)
                for q in range(3 if r < 6 else 2):
                    c = ("e8e4da", "d8e4ea", "eadad0")[(i + q) % 3]
                    k.box((bw, bh, .19), (x + bw / 2, y + .009 + bh * (q + .5), .05), CARD.of(c), (0, k.r.uniform(-2, 2), 0), bevel=.001)
                    k.text(names[(i + q) % 10], .013, (x + bw / 2, y + .009 + bh * (q + .5), .1475), PAINT.of(("1f4a7a", "7a2420", "1f6a5a")[(i + q) % 3]), font=HEAVY, depth=0, fine=1, width=bw * .85, res=1)
                x += bw + .012


@f_("pawn_window", 1)
def pawn_window(k, n):
    """A counter behind bars with a drawer under it, and the three balls."""
    w = 1.8
    k.box((w, 1.02, .50), (0, .51, 0), WOOD.of("5a3a24"), bevel=.006)
    for x in (-.60, 0, .60):
        k.box((.50, .70, .014), (x, .54, .252), WOOD.of("6a4630"), bevel=.005)
        k.box((.40, .60, .010), (x, .54, .260), WOOD.of("4c301e"), bevel=.004, fine=2)
    k.box((w + .08, .05, .62), (0, 1.045, .02), WOOD.of("3a2418"), bevel=.010)
    for s in (-1, 1):
        k.box((.09, 1.35, .12), (s * (w / 2 - .045), 1.745, .05), WOOD.of("5a3a24"), bevel=.006)
    k.box((w, .26, .16), (0, 2.32, .05), WOOD.of("5a3a24"), bevel=.008)
    k.text("WE BUY ANYTHING", .085, (0, 2.355, .1315), PAINT.of("e0b040"), font=HEAVY, depth=.003, width=1.6)
    k.text("no questions, some paperwork", .034, (0, 2.245, .1315), PAINT.of("e0b040"), font=SANS, depth=0, fine=1)
    for i in range(14):
        x = -w / 2 + .15 + i * (w - .30) / 13
        lo = 1.32 if abs(x) < .24 else 1.07
        rod(k, (x, lo, .05), (x, 2.19, .05), .0085, BRASS.shade(.7), 8)
        k.ball(.015, (x, 1.75, .05), BRASS.shade(.7), 8, fine=1)
    for y in (1.32, 1.75):
        k.box((w - .16, .030, .010), (0, y, .05), BRASS.shade(.65), bevel=.002)
    k.box((.50, .012, .30), (0, 1.075, .12), STEEL, bevel=.003)   # the tray through
    k.box((.44, .004, .22), (0, 1.083, .12), STEEL.shade(.7), bevel=0, fine=1)
    k.box((.075, .004, .050), (-.10, 1.0855, .15), PAPER.of("e8dcb8"), (0, 14, 0), bevel=0, fine=1)
    k.lathe([(.012, -.001), (.014, 0), (.012, .001)], (.06, 1.087, .13), BRASS, sides=16, edges=())
    k.box((.26, .20, .003), (.56, 1.55, .064), WHITE, (0, 0, -2), bevel=0)
    for i, t in enumerate(("GUNS GO", "BACK TO", "THE FRONT")):
        k.text(t, .030, (.56, 1.605 - i * .052, .067), RED if i == 2 else BLACK, (0, 0, -2), font=HEAVY, depth=0, fine=1, width=.23)
    k.box((.20, .14, .003), (-.58, 1.54, .064), PAPER.of("e8dcb8"), (0, 0, 3), bevel=0)
    k.text("not a museum", .020, (-.58, 1.56, .067), BLACK, (0, 0, 3), font=HAND, depth=0, fine=1, res=1)
    k.text("not a bank", .020, (-.58, 1.52, .067), BLACK, (0, 0, 3), font=HAND, depth=0, fine=1, res=1)
    rod(k, (-.72, 2.40, .13), (-.72, 2.40, .42), .010, CAST, 8)
    for x, y, z in ((-.72, 2.22, .40), (-.80, 2.30, .28), (-.64, 2.30, .28)):
        rod(k, (x, y, z), (-.72, 2.40, z), .004, CAST, 5, fine=1)
        k.ball(.055, (x, y, z), BRASS, 16)


# ------------------------------------------------------------------------------------------------------------ the kitchen's
@f_("walk_in_door", 2)
def walk_in_door(k, n):
    """The cooler's heavy door, shut; and with strips to walk through."""
    w, h = 1.25, 2.25
    k.box((.12, h, .14), (-w / 2, h / 2, 0), STEEL, bevel=.004)
    k.box((.12, h, .14), (w / 2, h / 2, 0), STEEL, bevel=.004)
    k.box((w + .12, .14, .14), (0, h + .03, 0), STEEL, bevel=.004)
    k.box((.16, .10, .05), (.38, h + .03, .09), CAST, bevel=.006, fine=1)
    k.lathe([(.035, 0), (.035, .014), (0, .016)], (-.42, h + .03, .072), WHITE, (90, 0, 0), sides=18)
    k.tube([(-.42, h + .03, .090), (-.405, h + .05, .090)], .0016, RED, 4, fine=1)
    if n == 0:
        k.box((w - .10, h - .06, .10), (0, h / 2 - .01, .060), STEEL.shade(1.08), bevel=.014)
        k.box((w - .10, .42, .004), (0, .26, .112), ZINC, bevel=.001)                      # kick plate
        k.box((.30, .36, .012), (0, 1.55, .108), CAST, bevel=.010)
        k.box((.24, .30, .006), (0, 1.55, .114), GLASS.of("9ab8c4"), bevel=0)
        for y in (.45, 1.15, 1.85):
            k.box((.20, .070, .030), (-w / 2 + .10, y, .122), CHROME, bevel=.008)
            k.cyl(.020, .10, (-w / 2 + .01, y, .115), CHROME, sides=12)
        k.box((.09, .24, .035), (w / 2 - .11, 1.08, .125), CHROME, bevel=.008)             # the latch
        k.tube([(w / 2 - .11, 1.16, .14), (w / 2 - .13, 1.17, .20), (w / 2 - .19, 1.10, .215), (w / 2 - .19, .92, .20)], .014, CHROME, 9)
        k.box((.20, .27, .003), (.02, 1.17, .1125), WHITE, (0, 0, 1.5), bevel=0, fine=1)
        k.text("YOU ARE", .022, (.02, 1.255, .1145), BLACK, (0, 0, 1.5), font=HEAVY, depth=0, fine=1)
        k.text("NOT LOCKED IN", .020, (.02, 1.215, .1145), RED, (0, 0, 1.5), font=HEAVY, depth=0, fine=1, width=.18)
        k.text("push the green knob", .013, (.02, 1.165, .1145), BLACK, (0, 0, 1.5), font=SANS, depth=0, fine=2)
        k.text("then push harder", .013, (.02, 1.135, .1145), BLACK, (0, 0, 1.5), font=SANS, depth=0, fine=2)
        return
    k.box((w - .10, .02, .10), (0, .010, 0), ZINC, bevel=.003)
    k.box((w - .10, .05, .02), (0, h - .07, .01), CHROME, bevel=.003)
    v = GLASS.of("d0dcd8")
    for i in range(8):
        x = -w / 2 + .13 + i * .1415
        a = k.r.uniform(-5, 5) + (24 if i == 5 else 0)
        dx = math.sin(math.radians(a)) * .06
        o = [(x - .085, .05), (x + .085, .05), (x + .085, h - .06), (x - .085, h - .06)]
        k.cut([(px + (dx if py < 1 else 0), py) for px, py in o], .003, (0, 0, .012 if i % 2 else -.004), v, (0, 0, 0), bevel=0)
        k.box((.004, h - .14, .005), (x - .085 + dx * .5, h / 2, .014 if i % 2 else -.002), PAINT.of("c8d0cc"), (0, 0, -dx * 13), bevel=0, fine=1)
        for q in (-.04, .04):
            k.bolt((x + q, h - .07, .022), .006, STEEL, (90, 0, 0), fine=2)


# --------------------------------------------------------------------------------------------------------------- at home
@f_("folding_table", 2)
def folding_table(k, n):
    """For a yard sale, a poker night, a stakeout; and one folded against the wall."""
    top = PLASTIC.of("e0ddd2")
    if n:
        k.push((0, .385, .10), (80, 0, 0))
    else:
        k.push((0, .735, 0))
    k.box((1.80, .042, .74), (0, 0, 0), top, bevel=.012)
    k.box((1.72, .004, .66), (0, .021, 0), top.shade(.96), bevel=.001, fine=1)
    for s in (-1, 1):
        k.box((1.66, .035, .025), (0, -.034, s * .33), GRAY, bevel=.003)
        if n:
            k.tube([(s * .80, -.045, -.28), (s * .10, -.055, -.28), (s * .10, -.055, .28), (s * .80, -.045, .28)], .013, GRAY, 8)
        else:
            k.tube([(s * .66, -.03, -.29), (s * .72, -.715, -.29), (s * .72, -.722, -.24), (s * .72, -.722, .24), (s * .72, -.715, .29), (s * .66, -.03, .29)], .013, GRAY, 8)
            rod(k, (s * .685, -.33, -.29), (s * .685, -.33, .29), .010, GRAY, 7)
            for q in (-1, 1):
                rod(k, (s * .685, -.33, q * .10), (s * .32, -.04, q * .10), .008, GRAY, 6, fine=1)
                k.lathe([(.016, 0), (.016, .02), (0, .021)], (s * .72, -.735, q * .24), BLACK, sides=10, fine=1)
    if n == 0:                                                    # rings of cups, a burn
        for i in range(3):
            k.lathe([(.034, 0), (.036, .0006), (.038, 0)], (-.4 + i * .33, .0232, .1 - i * .13), PAINT.of("8a6a42"), sides=20, edges=(), fine=1)
    else:
        k.box((.20, .018, .05), (0, -.03, .385), BLACK, bevel=.004)
    k.pop()


@f_("closet_rack", 2)
def closet_rack(k, n):
    """What somebody wears: a rail on wheels; and the inside of a closet with shoes and boxes."""
    if n == 0:
        w, y = 1.35, 1.62
        for s in (-1, 1):
            rod(k, (s * w / 2, .10, 0), (s * w / 2, y, 0), .014, CHROME, 10)
            rod(k, (s * w / 2, .10, -.26), (s * w / 2, .10, .26), .014, CHROME, 9)
            for z in (-.25, .25):
                k.cyl(.035, .022, (s * w / 2, .036, z), RUBBER, (0, 0, 90), sides=14)
                rod(k, (s * w / 2, .05, z), (s * w / 2, .10, z), .008, STEEL, 7, fine=1)
        rod(k, (-w / 2, y, 0), (w / 2, y, 0), .014, CHROME, 10)
        rod(k, (-w / 2, .14, 0), (w / 2, .14, 0), .010, CHROME, 8)
        m = 10
        for i in range(m):
            x = -w / 2 + .10 + i * .118 + k.r.uniform(-.015, .015)
            hanger(k, x, y, 0, fine=1)
            if i == 7:
                continue
            garment(k, x, y, 0, CLOTHES[(i * 3 + 1) % 10], ("shirt", "shirt", "coat", "dress", "shirt", "pants")[(i * 5) % 6])
        return
    w, h, d = 1.6, 2.2, .58
    for s in (-1, 1):
        k.box((.03, h, d), (s * w / 2, h / 2, 0), WHITE, bevel=.003)
    k.box((w, h, .012), (0, h / 2, -d / 2), WHITE.shade(.93), bevel=0)
    k.box((w - .03, .022, d - .06), (0, 1.82, -.02), WHITE, bevel=.003)
    k.box((w - .03, .022, d - .16), (0, .30, -.06), WHITE, bevel=.003)
    rod(k, (-w / 2, 1.74, 0), (w / 2, 1.74, 0), .015, CHROME, 10)
    for i in range(12):
        x = -w / 2 + .09 + i * .115 + (.10 if i > 8 else 0)
        if i == 11:
            continue
        hanger(k, x, 1.74, 0, STEEL if i % 3 else RAW, fine=1)
        garment(k, x, 1.74, 0, CLOTHES[(i * 7 + 4) % 10], ("coat", "shirt", "shirt", "dress", "pants", "shirt", "coat")[(i * 2) % 7])
    for i in range(3):                                            # boxes up there, one with a name on it
        bw, bh = (.36, .30, .42)[i], (.22, .16, .26)[i]
        k.box((bw, bh, .36), (-.54 + i * .50, 1.832 + bh / 2, -.05), CARD.of(("b89468", "3a4a62", "c8a878")[i]), (0, k.r.uniform(-4, 4), 0), bevel=.002)
    k.text("DAD", .055, (.46, 1.97, .148), BLACK, font=HAND, depth=0, fine=1, res=1)
    k.text("XMAS", .050, (-.54, 1.945, .148), BLACK, font=HAND, depth=0, fine=1, res=1)
    for i in range(4):
        for s in (-1, 1):
            k.push((-.58 + i * .37 + s * .050, .311 if i % 2 else 0, .04 if i % 2 else .10), (0, k.r.uniform(-8, 8), 0))
            shoe(k, i % 2, SHOES[(i * 3 + 2) % 8])
            k.pop()


# ------------------------------------------------------------------------------------------------------------ the precinct
@f_("interrogation_table", 1)
def interrogation_table(k, n):
    """Steel, bolted down, with a bar for the cuffs, a recorder, and old coffee."""
    k.box((1.50, .035, .76), (0, .735, 0), STEEL, bevel=.006)
    k.box((1.44, .06, .70), (0, .69, 0), GRAY.shade(.8), bevel=.004)
    for x in (-.64, .64):
        for z in (-.28, .28):
            k.box((.055, .67, .055), (x, .345, z), GRAY.shade(.8), bevel=.004)
            k.box((.12, .010, .12), (x, .005, z), GRAY.shade(.7), bevel=.002)
            for q in (-1, 1):
                k.bolt((x + q * .043, .011, z + q * .043), .008, STEEL, fine=1)
    k.tube([(-.13, .752, -.10), (-.13, .80, -.10), (-.11, .82, -.10), (.11, .82, -.10), (.13, .80, -.10), (.13, .752, -.10)], .010, CHROME, 9)
    for s in (-1, 1):
        k.box((.05, .006, .05), (s * .13, .755, -.10), STEEL, bevel=.002, fine=1)
        k.lathe([(.034, -.004), (.040, -.003), (.040, .003), (.034, .004)], (s * .055, .762, -.05), CHROME, (0, 0, 8 * s), sides=20)     # empty cuffs
    for i in range(4):
        k.push((-.024 + i * .016, .772 + .016 * abs(i - 1.5), -.075), (90 * (i % 2), 0, 0))
        k.lathe([(.0065, -.0016), (.010, 0), (.0065, .0016)], (0, 0, 0), CHROME, (90, 0, 0), sides=7, squash=(1.3, 1), fine=1)
        k.pop()
    k.push((.42, .753, .10), (0, -14, 0))                          # it is recording
    k.box((.22, .050, .15), (0, .025, 0), BLACK, bevel=.006)
    k.box((.10, .003, .060), (-.03, .0515, .01), GLASS, bevel=0)
    for s in (-1, 1):
        k.cyl(.016, .003, (-.03 + s * .024, .0505, .01), WHITE, sides=12, bevel=0, fine=1)
    k.ball(.005, (.085, .051, -.05), glow("ff2010", 4), 8)
    for i in range(5):
        k.box((.018, .010, .014), (-.06 + i * .024, .052, .058), RED if i == 0 else GRAY, bevel=.002, fine=1)
    k.pop()
    k.push((-.42, .753, .14), (0, 9, 0))                           # the file, face down for now
    k.box((.235, .006, .305), (0, .003, 0), CARD.of("c8a878"), bevel=.001)
    k.box((.215, .003, .280), (.008, .0075, .004), PAPER, (0, 2, 0), bevel=0)
    k.pane(.055, .070, (-.05, .0095, -.075), "photo", (-90, 0, 0), fine=1)
    for i in range(9):
        k.box((.17 - (i % 3) * .03, .0004, .0025), (.01, .0092, -.02 + i * .015), HOLE, bevel=0, fine=2)
    rod(k, (.06, .014, -.04), (.13, .014, .08), .004, RED, 7)
    k.pop()
    k.lathe([(0, 0), (.028, 0), (.036, .085), (.038, .088), (.034, .086), (.030, .050), (0, .050)], (-.12, .753, .22), PAPER.of("e8e4da"), sides=18)
    k.cyl(.0315, .002, (-.12, .806, .22), PAINT.of("2a1a10"), sides=18, bevel=0, fine=1)
    k.lathe([(.029, 0), (.031, .0006), (.033, 0)], (-.02, .7535, .27), PAINT.of("5a3a22"), sides=20, edges=(), fine=1)
    for i, t in enumerate(("I DIDNT", "NOBODY DID")):              # scratched into the edge by the ones before
        k.text(t, .016, (-.45 + i * .30, .7535, -.30 + i * .03), HOLE, (-90, 0, 4 - i * 9), font=HAND, depth=0, fine=2, res=1)


@f_("holding_cell", 3)
def holding_cell(k, n):
    """The front of a cell in 1.2 m pieces: bars, bars with a door, the door open."""
    w, h = 1.2, 2.4
    for y in (.05, 1.18, 2.35):
        if n and y == 1.18:
            continue
        if n and y == .05:
            k.box((w, .012, .07), (0, .006, 0), JAIL.shade(.8), bevel=.002)
            continue
        k.box((w, .055, .035), (0, y, 0), JAIL, bevel=.004)
    if n == 0:
        for i in range(10):
            x = -w / 2 + .06 + i * .12
            rod(k, (x, .02, 0), (x, h, 0), .0125, JAIL, 10)
        m = FABRIC.of("8a9aa8")                                       # a towel drying
        k.sheet(.34, .52, lambda u, v: .010 * math.sin(u * 14) * (1.2 - v), (-.24, .945, .030), m, (90, 0, 0), nx=10, nz=5)
        k.sheet(.33, .40, lambda u, v: .008 * math.sin(u * 11 + 1) * (1.2 - v), (-.24, 1.005, -.030), m.shade(.85), (90, 0, 0), nx=8, nz=4)
        k.box((.342, .010, .066), (-.24, 1.211, 0), m, bevel=.003)
        k.box((.336, .030, .003), (-.24, .74, .040), RED, bevel=0, fine=1)
        return
    for s in (-1, 1):
        k.box((.075, h, .075), (s * (w / 2 - .0375), h / 2, 0), JAIL, bevel=.006)
    x0, x1 = -.52, .52
    k.push((x0, 0, 0), (0, -68 if n == 2 else 0, 0))
    k.push((-x0, 0, 0))
    a = lambda y, hh=.05: k.box((x1 - x0 - .01, hh, .040), (0, y, 0), JAIL, bevel=.004)
    for y in (.05, 2.28):
        a(y)
    for s in (-1, 1):
        k.box((.045, 2.28, .040), (s * .495, 1.165, 0), JAIL, bevel=.004)
    for i in range(8):
        x = -.40 + i * .1143
        if i >= 5:
            rod(k, (x, .05, 0), (x, .92, 0), .0125, JAIL, 9)
            rod(k, (x, 1.24, 0), (x, 2.28, 0), .0125, JAIL, 9)
        elif 1 <= i <= 4:
            rod(k, (x, .05, 0), (x, 1.02, 0), .0125, JAIL, 9)
            rod(k, (x, 1.14, 0), (x, 2.28, 0), .0125, JAIL, 9)
        else:
            rod(k, (x, .05, 0), (x, 2.28, 0), .0125, JAIL, 9)
    k.box((.46, .030, .10), (-.115, 1.02, .02), JAIL, bevel=.003)      # the slot for the tray
    k.box((.46, .025, .040), (-.115, 1.14, 0), JAIL, bevel=.003)
    k.box((.35, .34, .075), (.32, 1.08, 0), JAIL.shade(.85), bevel=.006)
    k.cyl(.022, .012, (.34, 1.14, .042), BRASS, (90, 0, 0), sides=16)
    k.box((.006, .018, .004), (.34, 1.138, .049), HOLE, bevel=0, fine=1)
    k.tube([(.24, 1.00, .04), (.24, 1.00, .085), (.40, 1.00, .085), (.40, 1.00, .04)], .010, STEEL, 8)
    k.text("3", .075, (.44, 1.20, .0395), BLACK, font=HEAVY, depth=0, fine=1)
    k.pop()
    k.pop()
    for y in (.35, 1.95):
        k.cyl(.020, .13, (x0 - .005, y, .030), STEEL, sides=12)


@f_("alarm_panel", 2)
def alarm_panel(k, n):
    """By the door: numbers and thirty seconds; and the bell box outside."""
    if n == 0:
        k.box((.17, .13, .026), (0, 0, .013), WHITE, bevel=.006)
        k.box((.090, .032, .002), (-.030, .036, .0268), glow("7ad0a0", .9), bevel=0)
        k.text("ARMED  00:30", .0095, (-.030, .036, .0282), BLACK, font=HEAVY, depth=0, fine=1)
        for r in range(4):
            for c in range(3):
                k.box((.020, .0135, .005), (-.060 + c * .025, .008 - r * .0175, .0275), GRAY.shade(1.3), bevel=.002, fine=1)
                k.text("123456789*0#"[r * 3 + c], .0075, (-.060 + c * .025, .008 - r * .0175, .0303), BLACK, font=HEAVY, depth=0, fine=2)
        for i, (t, c) in enumerate((("AWAY", GRAY), ("STAY", GRAY), ("PANIC", RED))):
            k.box((.046, .018, .005), (.047, .004 - i * .024, .0275), c, bevel=.002, fine=1)
            k.text(t, .0075, (.047, .004 - i * .024, .0303), WHITE, font=HEAVY, depth=0, fine=2)
        k.ball(.004, (.047, .036, .0268), glow("ff2010", 4), 8)
        k.box((.036, .036, .0008), (.052, -.085, .003), PAPER.of("f0e070"), (0, 0, -6), bevel=0)      # the code, on a note
        k.text("1234", .010, (.052, -.083, .0040), BLACK, (0, 0, -6), font=HAND, depth=0, fine=1, res=1)
        return
    k.cut([(-.13, -.10), (.13, -.10), (.15, .02), (.10, .13), (-.10, .13), (-.15, .02)], .075, (0, 0, .0375), PAINT.of("b8302a"), bevel=.010)
    k.text("GULLWATCH", .036, (0, .035, .0760), WHITE, font=HEAVY, depth=0, width=.24)
    k.text("ALARMS", .026, (0, -.015, .0760), WHITE, font=SANS, depth=0)
    for i in range(4):
        k.box((.12, .006, .004), (0, -.050 - i * .012, .0752), HOLE, bevel=0, fine=1)
    k.lathe([(.026, 0), (.026, .02), (.018, .034), (0, .038)], (0, .13, .040), GLASS.of("e07020"), sides=16)
    k.ball(.010, (0, .142, .040), glow("ff8020", 2), 8, fine=1)


@f_("pipes_wall", 2)
def pipes_wall(k, n):
    """A basement wall: copper, iron, a valve, a meter; and the one that drips."""
    w = 1.6
    for i, (y, r, m) in enumerate(((2.05, .055, CAST), (1.86, .028, COPPER), (1.76, .028, COPPER), (1.60, .034, ZINC))):
        rod(k, (-w / 2, y, .10), (w / 2, y, .10), r, m, 14)
        for x in (-.55, .10, .62):
            k.lathe([(r + .001, -.014), (r + .006, -.010), (r + .006, .010), (r + .001, .014)], (x, y, .10), STEEL, (0, 0, 90), sides=14, fine=1)
            k.box((.022, .010, .10), (x, y + r + .004, .05), STEEL, bevel=.001, fine=2)
    for x, y in ((-.38, 1.86), (-.26, 1.76)):
        k.lathe([(.034, -.05), (.036, -.045), (.036, .045), (.034, .05)], (x, y, .10), COPPER.shade(.9), (0, 0, 90), sides=14)
        rod(k, (x, y, .10), (x, .0, .10), .024, COPPER, 12)
        k.lathe([(.034, 0), (.036, .008), (.030, .020), (.030, .055), (.036, .066), (.034, .075)], (x, 1.05, .10), BRASS, sides=14)
        rod(k, (x, 1.088, .10), (x, 1.088, .165), .008, BRASS, 8)
        c = RED if x < -.3 else PAINT.of("2a5a9a")
        k.lathe([(.036, -.005), (.044, 0), (.036, .005)], (x, 1.088, .170), c, (90, 0, 0), sides=18)
        for q in range(3):
            k.push((x, 1.088, .170), (0, 0, q * 60))
            k.box((.075, .008, .006), (0, 0, 0), c, bevel=.001, fine=1)
            k.pop()
        k.box((.036, .060, .001), (x + .03, .985, .125), PAPER.of("e8dcb8"), (0, 0, -8), bevel=0, fine=1)
    k.text("HOT", .012, (-.35, .985, .1262), BLACK, (0, 0, -8), font=HAND, depth=0, fine=2, res=1)
    k.text("ALSO", .010, (-.23, .985, .1262), BLACK, (0, 0, -8), font=HAND, depth=0, fine=2, res=1)
    rod(k, (.45, 2.05, .10), (.45, .0, .10), .055, CAST, 16)                             # the drain, cast iron with hubs
    for y in (.35, 1.35):
        k.lathe([(.056, -.05), (.072, -.045), (.074, .03), (.066, .04), (.056, .045)], (.45, y, .10), CAST, sides=16)
    k.cyl(.045, .04, (.45, .72, .165), CAST, (90, 0, 0), sides=14)
    k.cyl(.020, .02, (.45, .72, .190), BRASS, (90, 0, 0), sides=4)
    k.push((.05, 1.60, .10))                                                              # a gauge
    rod(k, (0, 0, 0), (0, .085, .01), .010, BRASS, 8)
    k.lathe([(0, -.016), (.046, -.016), (.048, .010), (.043, .014), (.040, .008)], (0, .125, .015), CHROME, (90, 0, 0), sides=22)
    k.pane(.074, .074, (0, .125, .0245), "gas_dial")
    k.pop()
    if n:
        k.lathe([(.033, -.045), (.037, -.030), (.036, .030), (.033, .045)], (-.62, 1.60, .10), Mat("rubber", "b8b4a8"), (0, 0, 90), sides=12)       # tape, a lot of it
        k.tube([(-.62, 1.565, .11), (-.62, 1.53, .11)], [.004, .0015], GLASS, 6, fine=1)
        k.lathe([(0, .004), (.105, .004), (.13, .26), (.137, .262), (.137, .268), (.127, .268), (.105, .03), (0, .03)], (-.62, 0, .16), PLASTIC.of("d8d4c4"), sides=22)
        k.cyl(.118, .002, (-.62, .16, .16), GLASS.of("8aa0a4"), sides=22, bevel=0)
