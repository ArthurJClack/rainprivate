"""What comes out of pockets, from under a seat and off a belt: cards with (blurred) faces, things to hit with, things to throw, loose rounds.
Items like in things.py: they lie at y = 0, long things along x."""
import math

from kit import CARD, CAST, CHROME, FABRIC, GLASS, LEATHER, PAINT, PAPER, PLASTIC, RAW, RUBBER, RUST, STEEL, WOOD, ZINC, Mat, glow
from . import model
from .guns import HOLE
from .rough import WHITE, lay
from .shops import BLACK, RED
from .tools import BRASS, HEAVY, SANS, TAU, flat, ring, rod

HAND = "C:/Windows/Fonts/segoeprb.ttf"
OD = PAINT.of("4a5236")
COPPER = BRASS.shade(.72)
UP = (-90, 0, 0)
YELLOW_ = PAINT.of("d8b020")


def across(k, y=0.0, turn=0, z=0.0, x=0.0):
    """What a lathe makes lies along x then, its foot at the left."""
    k.push((x, y, z), (0, turn, -90))


@model("items", "id_card", 6)
def id_card(k, n):
    """A license, a license from a basement, press, police, a hospital badge on a clip, a ferry pass."""
    if n < 2:
        k.box((.0856, .0010, .054), (0, .0005, 0), PLASTIC.of("e8ecec"), bevel=.0002)
        k.pane(.0852, .0536, (0, .00115, 0), "id_license", UP, tint=(1, 1, 1) if n == 0 else (1.0, .93, .86))
        if n:                                                    # the corner comes loose, and the ink ran
            k.box((.020, .0004, .016), (.034, .0024, .020), GLASS, (8, 0, 14), bevel=0)
            k.box((.030, .0002, .0012), (.012, .0014, .0085), PAINT.of("7a5a8a"), (0, 3, 0), bevel=0, fine=1)
        return
    if n == 5:
        k.box((.086, .0005, .054), (0, .0004, 0), PAPER.of("dfe8ea"), bevel=0)
        k.box((.086, .0002, .015), (0, .0008, -.0195), PAINT.of("1f5a7a"), bevel=0)
        k.text("CASCARA FERRIES", .0052, (0, .0011, -.0195), WHITE, UP, font=HEAVY, depth=0, fine=1)
        k.text("10 RIDES", .0085, (-.012, .0010, -.004), PAINT.of("1f5a7a"), UP, font=HEAVY, depth=0, fine=1)
        k.text("no refunds for fog", .0030, (-.012, .0010, .005), BLACK, UP, font=SANS, depth=0, fine=2)
        for i in range(10):
            k.lathe([(0, 0), (.0026, 0)], (-.036 + i * .008, .0010, .0180), HOLE if i < 6 else PAINT.of("1f5a7a"), sides=8, least=6, fine=1)
        k.cut([(-.010, 0), (.010, 0), (.007, .006), (-.007, .006)], .0002, (.030, .0010, .002), PAINT.of("1f5a7a"), UP, bevel=0, fine=1)
        k.box((.008, .0002, .004), (.030, .0010, -.0065), PAINT.of("1f5a7a"), bevel=0, fine=1)
        return
    c = {2: PAINT.of("d8b020"), 3: PAINT.of("1c2c44"), 4: PAINT.of("1f7a6a")}[n]
    k.box((.062, .0022, .098), (0, .0011, 0), GLASS.of("d8e0e0"), bevel=.0006)
    k.box((.056, .0010, .090), (0, .0022, .001), WHITE, bevel=0)
    k.box((.056, .0002, .022), (0, .0029, -.033), c, bevel=0)
    k.text(("PRESS", "PHPD", "ST. BRENDAN")[n - 2], (.0110, .0110, .0058)[n - 2], (0, .0032, -.033), BLACK if n == 2 else WHITE, UP, font=HEAVY, depth=0, fine=1)
    k.pane(.030, .037, (0, .0029, .0000), "photo", UP)
    k.text(("Harbor Ledger", "RECORDS, FLOOR 2", "NIGHT NURSE")[n - 2], .0040, (0, .0029, .0245), BLACK, UP, font=SANS, depth=0, fine=1)
    k.text(("exp. last year", "visitor? no.", "ask me about Tuesday")[n - 2], .0028, (0, .0029, .0315), BLACK, UP, font=SANS, depth=0, fine=2)
    for i in range(18):
        k.box((.0006 + .0007 * ((i * 7) % 3), .0002, .005), (-.020 + i * .0024, .0029, .0395), BLACK, bevel=0, fine=2)
    k.box((.014, .0014, .003), (0, .0024, -.0465), HOLE, bevel=0, fine=1)
    if n == 4:                                                   # a clip and its strap
        k.box((.009, .0016, .030), (0, .0036, -.060), GLASS, bevel=0)
        k.box((.014, .008, .024), (0, .004, -.082), CHROME, bevel=.0015)
        return
    p = [(0, .004, -.048), (.004, .003, -.062), (.030, .002, -.095), (.075, .002, -.115), (.110, .002, -.080), (.085, .002, -.035), (.060, .003, -.055), (.050, .005, -.100), (.012, .004, -.090), (-.004, .004, -.062), (0, .004, -.048)]
    k.tube(p, .0045, FABRIC.of("d8b020" if n == 2 else "1c2c44"), 5, flat=.25)
    k.lathe([(.004, -.0008), (.0055, 0), (.004, .0008)], (0, .0045, -.052), CHROME, sides=10, edges=(), fine=1)


def grip(k, x0, x1, r, m, rings=0):
    across(k, r, 0, 0, x0)
    l = x1 - x0
    k.lathe([(0, 0), (r * .85, .001), (r, l * .12), (r * .88, l * .45), (r * 1.02, l * .85), (r * .9, l), (0, l)], (0, 0, 0), m, sides=12, squash=(.72, 1))
    for i in range(rings):
        t = .15 + .7 * i / max(rings - 1, 1)
        k.lathe([(r * .90, l * t - .002), (r * 1.06, l * t), (r * .90, l * t + .002)], (0, 0, 0), m.shade(.7), sides=12, squash=(.72, 1), fine=2)
    k.pop()


@model("items", "melee", 11)
def melee(k, n):
    """Hunting knife, folding knife, machete, knuckles, baton, chain, pool cue, half a bottle, boat hook, fire axe, a bat with a history."""
    if n == 0:
        grip(k, -.125, -.010, .015, LEATHER.of("6a4428"), 7)
        k.box((.008, .016, .052), (-.006, .011, 0), BRASS, bevel=.002)
        flat(k, [(0, -.015), (.105, -.015), (.140, -.006), (.158, .010), (.110, .013), (0, .015)], .0042, .009, STEEL.shade(1.15), bevel=.0012)
        k.box((.090, .0046, .003), (.055, .0112, -.006), STEEL.shade(.8), bevel=0, fine=1)
        for i in range(7):
            k.box((.0025, .005, .004), (.020 + i * .008, .0112, -.0135), HOLE, (0, 30, 0), bevel=0, fine=2)
        k.ball(.013, (-.128, .012, 0), BRASS, 10, squash=(.7, .8, 1))
    elif n == 1:
        k.push((0, 0, 0), (0, 0, 0))
        flat(k, k.rounded(.118, .026, .010), .0055, 0, CAST, bevel=.001)
        flat(k, k.rounded(.116, .024, .009), .0040, .0060, STEEL.shade(.8), bevel=.0005)
        flat(k, k.rounded(.118, .026, .010), .0055, .0100, CAST, bevel=.001)
        k.push((.050, .0062, 0), (0, 24, 0))
        flat(k, [(0, -.011), (.070, -.012), (.100, .004), (.060, .011), (0, .010)], .0034, 0, CHROME, bevel=.001)
        k.cyl(.0035, .009, (.012, .0025, .002), CAST, sides=8, fine=1)
        k.pop()
        for x in (-.048, .050):
            k.cyl(.0045, .0014, (x, .0160, 0), STEEL, sides=8, bevel=0, fine=1)
        k.box((.036, .0016, .007), (-.01, .0158, .0075), CHROME, bevel=.0004, fine=1)
        k.pop()
    elif n == 2:
        grip(k, -.29, -.155, .017, RUBBER.of("22241f"), 9)
        flat(k, [(-.165, -.016), (.10, -.022), (.235, -.031), (.285, -.010), (.300, .024), (.05, .024), (-.165, .015)], .0034, .012, STEEL, bevel=.001)
        k.tube([(-.165, .0139, -.016), (.10, .0139, -.022), (.235, .0139, -.031), (.285, .0139, -.010)], .0022, CHROME, 4, flat=.6, fine=1)
        k.box((.12, .0004, .010), (.12, .0158, .012), RUST, (0, 4, 0), bevel=0, fine=1)
        k.tube([(-.285, .017, .004), (-.33, .006, .02), (-.36, .004, -.004), (-.325, .004, -.022), (-.286, .012, -.004)], .0022, FABRIC.of("3a3c34"), 5)
        k.text("CEDAR CREEK", .0085, (.02, .0157, .002), HOLE, UP, font=HEAVY, depth=0, fine=2, res=1)
    elif n == 3:
        for i in range(4):
            x = -.039 + i * .026
            k.push((x, .006, -.003 - (.004 if i in (1, 2) else 0)))
            k.lathe([(.0105, -.0055), (.0150, -.0045), (.0160, 0), (.0150, .0045), (.0105, .0055), (.0098, 0)], (0, 0, 0), BRASS, sides=18, edges=())
            k.box((.012, .010, .008), (0, 0, -.017), BRASS, bevel=.003)
            k.pop()
        k.tube([(-.046, .006, .010), (-.038, .006, .028), (-.024, .006, .036), (.024, .006, .036), (.038, .006, .028), (.046, .006, .010)], .0065, BRASS, 9)
        for x in (-.013, .013):
            rod(k, (x, .006, .010), (x * .9, .006, .036), .0050, BRASS, 8)
    elif n == 4:
        across(k, .0155, 0, 0, -.27)
        k.lathe([(0, 0), (.0135, 0), (.0155, .006), (.0150, .20), (.0125, .205), (0, .205)], (0, 0, 0), RUBBER, sides=16)
        for i in range(12):
            k.lathe([(.0150, .020 + i * .0135), (.0162, .024 + i * .0135), (.0150, .028 + i * .0135)], (0, 0, 0), RUBBER.shade(.8), sides=16, fine=1)
        k.lathe([(.0105, .20), (.0105, .37), (.0090, .374)], (0, 0, 0), CHROME, sides=14)
        k.lathe([(.0078, .37), (.0078, .525), (.0095, .527), (.0110, .533), (.0095, .541), (0, .542)], (0, 0, 0), CHROME, sides=14)
        k.pop()
    elif n == 5:
        m = 34
        for i in range(m):
            t = i / (m - 1)
            a = t * TAU * 2.1
            r = .060 + .035 * t
            x, z = math.cos(a) * r * (1.25 - .2 * t), math.sin(a) * r
            k.push((x, .0065 + (.007 if t > .55 and i % 2 else 0), z), (90 if i % 2 else 0, -math.degrees(a) + 90, 0))
            k.lathe([(.0068, -.0030), (.0100, 0), (.0068, .0030)], (0, 0, 0), STEEL if i % 7 else RUST, sides=8, squash=(1.55, 1), least=5)
            k.pop()
        k.box((.034, .016, .030), (.118, .008, .012), BRASS, (0, 24, 0), bevel=.003)
        k.tube([(.125, .008, .026), (.129, .008, .044), (.142, .008, .038), (.139, .008, .021)], .0030, CHROME, 7)
    elif n == 6:
        across(k, .0150, 0, 0, -.72)
        k.lathe([(0, 0), (.0150, .001), (.0148, .010)], (0, 0, 0), RUBBER, sides=14)
        k.lathe([(.0148, .010), (.0136, .30)], (0, 0, 0), WOOD.of("4a2416"), sides=14)
        k.lathe([(.0137, .09), (.0139, .20)], (0, 0, 0), FABRIC.of("d8d4c8"), sides=14, fine=1)
        k.lathe([(.0136, .30), (.0130, .42)], (0, 0, 0), WOOD.of("2a1610"), sides=14)
        for q in range(4):
            a = TAU * q / 4
            k.tube([(math.cos(a) * .0130, .42, math.sin(a) * .0130), (math.cos(a) * .0129, .52, math.sin(a) * .0129)], [.007, .0006], WOOD.of("2a1610"), 4, flat=.2, fine=1)
        k.lathe([(.0132, .70), (.0138, .701), (.0138, .725), (.0130, .726)], (0, 0, 0), BRASS, sides=14)
        k.lathe([(.0130, .42), (.0066, 1.42)], (0, 0, 0), WOOD.of("d0a468"), sides=14)
        k.lathe([(.0066, 1.42), (.0066, 1.440)], (0, 0, 0), WHITE, sides=12)
        k.lathe([(.0066, 1.440), (.0062, 1.447), (0, 1.449)], (0, 0, 0), PAINT.of("2a5a9a"), sides=12)
        k.pop()
    elif n == 7:
        g = GLASS.of("4a3416")
        across(k, .031, 0, 0, -.13)
        q = 22 if k.lod == 0 else 12 if k.lod == 1 else 7
        prof = [(.0145, 0), (.0150, .010), (.0128, .014), (.0135, .075), (.0200, .098), (.0300, .118)]
        k.lathe(prof, (0, 0, 0), g, sides=q)
        jag = [k.r.uniform(.128, .185) for _ in range(q)]
        v, f = [], []
        for i in range(q):
            a = TAU * i / q
            c, s = math.cos(a), math.sin(a)
            v += [(c * .0300, .118, s * .0300), (c * .0310, jag[i], s * .0310), (c * .0285, jag[i] - .004, s * .0285), (c * .0275, .118, s * .0275)]
        for i in range(q):
            a, b = i * 4, ((i + 1) % q) * 4
            f += [(a, a + 1, b + 1, b), (a + 1, a + 2, b + 2, b + 1), (a + 3, b + 3, b + 2, a + 2)]
        k.add(v, f, g, outward=True)
        k.lathe([(.0306, .120), (.0312, .1275)], (0, 0, 0), PAPER.of("d8cfa8"), sides=q, arc=200, fine=1)
        k.pop()
        for i in range(6):
            x, z = .085 + k.r.uniform(0, .06), k.r.uniform(-.05, .05)
            s = k.r.uniform(.006, .014)
            flat(k, [(x - s, -z), (x + s * .4, -z - s * .8), (x + s, -z + s * .5)], .002, 0, g, bevel=0, fine=0 if i < 3 else 1)
    elif n == 8:
        across(k, .016, 0, 0, -.90)
        k.lathe([(0, 0), (.0165, .001), (.0165, .11), (.0155, .115), (.0150, 1.70)], (0, 0, 0), PAINT.of("d8d4c0"), sides=14)
        k.lathe([(.0168, .0), (.0168, .12)], (0, 0, 0), RUBBER, sides=14, fine=1)
        k.lathe([(.0152, .90), (.0158, .905), (.0158, .955), (.0152, .96)], (0, 0, 0), RED, sides=14, fine=1)
        k.lathe([(.0170, 1.66), (.0175, 1.70), (.0120, 1.76), (.0070, 1.86), (.0030, 1.875), (0, 1.876)], (0, 0, 0), ZINC, sides=12)
        k.pop()
        k.tube([(.84, .016, 0), (.865, .016, -.030), (.855, .016, -.070), (.820, .016, -.088), (.790, .016, -.074)], [.0085, .0085, .0080, .0065, .0020], ZINC, 9)
    elif n == 9:
        k.tube([(-.42, .018, .030), (-.38, .018, .018), (-.20, .018, 0), (.10, .018, -.006), (.40, .018, 0)], [.021, .018, .0165, .0165, .0175], WOOD.of("c89a5a"), 12, flat=.75)
        k.tube([(-.35, .018, .013), (-.20, .018, 0)], .0185, RED, 12, flat=.77, fine=1)
        o = [(-.040, -.034), (.040, -.034), (.045, -.080), (.075, -.150), (.020, -.172), (-.045, -.166), (-.062, -.150), (-.040, -.080)]
        flat(k, [(x + .42, y) for x, y in o], .020, .008, RED, bevel=.006)
        flat(k, [(x * 1.03 + .42, y) for x, y in [(-.063, -.146), (.076, -.146), (.022, -.176), (-.046, -.170)]], .009, .0135, CHROME, bevel=.003)
        flat(k, [(.385, .020), (.455, .020), (.440, .060), (.430, .135), (.415, .150), (.408, .060)], .017, .0095, RED, bevel=.004)
        k.box((.080, .034, .062), (.42, .018, 0), RED, bevel=.006)
        k.text("PHFD 7", .022, (.41, .0291, .090), WHITE, UP, font=HEAVY, depth=0, fine=1, res=1)
    else:
        across(k, .034, 0, 0, -.42)
        k.lathe([(0, 0), (.022, .002), (.025, .010), (.019, .020), (.0125, .035), (.0125, .28), (.018, .42), (.031, .60), (.034, .74), (.030, .82), (.016, .838), (0, .842)], (0, 0, 0), WOOD.of("c8965a"), sides=18)
        k.lathe([(.0132, .035), (.0142, .20), (.0128, .27)], (0, 0, 0), FABRIC.of("26282c"), sides=16)
        for i in range(8):
            k.lathe([(.0134, .050 + i * .025), (.0152, .054 + i * .025), (.0134, .058 + i * .025)], (0, 0, 0), FABRIC.of("26282c"), sides=14, fine=2)
        for i in range(9):                                       # nails, bent by use
            a, y = k.r.uniform(0, TAU), .60 + i * .023
            c, s = math.cos(a), math.sin(a)
            k.tube([(c * .028, y, s * .028), (c * .052, y + .002, s * .052), (c * .064, y + k.r.uniform(-.008, .008), s * .064)], .0018, RUST if i % 2 else STEEL, 5)
            k.lathe([(0, 0), (.004, 0), (0, .0012)], (c * .064, y, s * .064), STEEL, sides=6, fine=1)
        k.pop()
        k.text("SORRY", .013, (.20, .0665, .003), HOLE, UP, font=HAND, depth=0, fine=1, res=1)


@model("items", "thrown", 6)
def thrown(k, n):
    """Smoke, flash, fragmentation, a bottle with a rag, a brick with a letter, tear gas. They lie as dropped, and only look the part."""
    def fuse(y):
        k.lathe([(.011, y), (.011, y + .010), (.008, y + .014), (.008, y + .030), (0, y + .031)], (0, 0, 0), ZINC, sides=12)
        k.box((.012, .013, .016), (0, y + .025, .002), ZINC, bevel=.002)
        k.tube([(0, y + .033, .004), (0, y + .034, .018), (0, y + .012, .034), (0, y - .045, .036)], .0060, STEEL, 6, flat=.45)
        k.tube([(-.012, y + .026, 0), (.016, y + .026, 0)], .0013, CHROME, 5, fine=1)
        k.tube([(.018 + .012 + math.cos(TAU * i / 16) * .012, y + .026, math.sin(TAU * i / 16) * .012) for i in range(16)], .0012, CHROME, 5, close=True)
    if n in (0, 5):
        across(k, .030, 0, 0, -.07)
        c = OD if n == 0 else PAINT.of("8a8f8c")
        k.lathe([(0, .003), (.024, 0), (.029, .001), (.030, .004), (.030, .118), (.027, .124), (.012, .126), (0, .126)], (0, 0, 0), c, sides=24)
        k.lathe([(.0304, .082), (.0304, .098)], (0, 0, 0), PAINT.of("9a4aa8") if n == 0 else PAINT.of("2a5a9a"), sides=24, fine=1)
        for i in range(6):
            a = TAU * i / 6
            k.cyl(.0028, .001, (math.cos(a) * .019, .1255, math.sin(a) * .019), HOLE, sides=8, bevel=0, fine=1)
        fuse(.126)
        k.push((0, .046, 0), (0, 0, 0))
        k.text("SMOKE" if n == 0 else "CS", .012 if n == 0 else .018, (-.0308, .0, .0), WHITE, (0, -90, 90), font=HEAVY, depth=0, fine=1, res=1)
        k.pop()
        k.pop()
    elif n == 1:
        across(k, .021, 0, 0, -.06)
        k.lathe([(0, 0), (.019, 0), (.021, .002), (.021, .014), (.016, .017), (.016, .094), (.021, .097), (.021, .110), (.018, .113), (0, .113)], (0, 0, 0), CAST, sides=6, angle=30)
        for r in range(3):
            for i in range(6):
                a = TAU * i / 6
                k.cyl(.0048, .0010, (math.cos(a) * .0150, .032 + r * .023, math.sin(a) * .0150), HOLE, (0, -math.degrees(a), 90), sides=10, bevel=0, fine=0 if i % 2 else 1)
        k.cyl(.0128, .078, (0, .055, 0), HOLE, sides=12, bevel=0, fine=2)
        fuse(.113)
        k.pop()
    elif n == 2:
        across(k, .032, 0, 0, -.045)
        k.lathe([(0, .002), (.012, 0), (.024, .008), (.031, .026), (.032, .042), (.028, .062), (.018, .075), (.011, .078), (0, .078)], (0, 0, 0), OD, sides=20)
        for j in range(3):
            y = .018 + j * .020
            r = (.0283, .0318, .0300)[j]
            k.lathe([(r - .001, y - .0009), (r + .0009, y), (r - .001, y + .0009)], (0, 0, 0), OD.shade(.6), sides=20, edges=(), fine=1)
        k.lathe([(.0312, .066 - .011), (.0302, .066 - .006)], (0, 0, 0), YELLOW_, sides=20, fine=1)
        fuse(.078)
        k.pop()
    elif n == 3:
        g = GLASS.of("5a7a3a")
        across(k, .036, 0, 0, -.14)
        k.lathe([(0, .004), (.030, 0), (.035, .004), (.036, .012), (.036, .150), (.030, .180), (.016, .210), (.0135, .222), (.0135, .272), (.0155, .274), (.0155, .284), (.012, .285)], (0, 0, 0), g, sides=22)
        k.lathe([(0, .006), (.032, .006), (.0335, .10), (0, .112)], (0, 0, 0), PAINT.of("b88a30"), sides=16, fine=1)
        k.lathe([(.0365, .050), (.0365, .120)], (0, 0, 0), PAPER.of("e0d4a8"), sides=22, arc=250)
        k.pop()
        k.tube([(.085, .036, 0), (.140, .036, 0), (.165, .028, .010), (.195, .010, .004), (.225, .006, .022), (.245, .005, .012)], [.008, .0115, .016, .018, .014, .004], FABRIC.of("c8c0ac"), 8, flat=.6)
        k.tube([(.146, .036, 0), (.170, .020, -.014), (.190, .006, -.034)], [.009, .012, .003], FABRIC.of("c8c0ac").shade(.8), 7, flat=.5, fine=1)
    elif n == 4:
        k.box((.200, .060, .094), (0, .030, 0), Mat("concrete", "8a3f2c"), bevel=.004)
        for x in (-.055, 0, .055):
            k.cyl(.013, .001, (x, .0604, .0), HOLE, sides=12, bevel=0, fine=1)
        k.box((.096, .064, .098), (.012, .031, 0), PAPER.of("e8e0c4"), (0, 2, 0), bevel=.003)
        for z in (-.018, .022):
            k.box((.006, .066, .100), (.012 + z, .031, 0), RUBBER.of("b8603a"), (0, 2, 0), bevel=.002, fine=1)
        k.text("MOVE", .017, (.010, .0635, -.018), BLACK, (-90, 2, 0), font=HAND, depth=0, fine=1, res=1)
        k.text("YOUR", .017, (.010, .0635, .006), BLACK, (-90, 2, 0), font=HAND, depth=0, fine=1, res=1)
        k.text("BOAT", .017, (.010, .0635, .030), RED, (-90, 2, 0), font=HAND, depth=0, fine=1, res=1)


def cartridge(k, at, turn, l, r, neck, kind, fine=0):
    """One round, its foot at `at`, along x. kind: ball, hollow, spire, shell, empty."""
    x, y, z = at
    k.push((x, y, z), (0, turn, -90))
    s = 14 if fine == 0 else 10
    if kind == "shell":
        k.lathe([(0, 0), (r * 1.09, 0), (r * 1.09, l * .035), (r * 1.01, l * .04), (r * 1.01, l * .26)], (0, 0, 0), BRASS, sides=s, fine=fine)
        k.lathe([(r, l * .26), (r, l * .97), (r * .8, l), (r * .3, l * .97), (0, l * .97)], (0, 0, 0), PLASTIC.of("a8241c"), sides=s, fine=fine)
        for i in range(3):
            k.box((r * 1.4, .0006, .0008), (0, l * .985, 0), HOLE, (0, i * 60, 0), bevel=0, fine=2)
    else:
        c = l * (.62 if kind in ("ball", "hollow", "empty") else .78)
        if kind == "spire":
            k.lathe([(0, 0), (r, 0), (r, l * .015), (r * .86, l * .022), (r * .86, l * .035), (r, l * .045), (r * .97, c * .78), (neck, c * .90), (neck, c)], (0, 0, 0), BRASS, sides=s, fine=fine)
        else:
            k.lathe([(0, 0), (r, 0), (r, l * .03), (r * .86, l * .045), (r * .86, l * .065), (r, l * .08), (r * .98, c)] + ([(r * .85, c), (r * .85, c * .3), (0, c * .3)] if kind == "empty" else []), (0, 0, 0), BRASS, sides=s, fine=fine)
        b = neck * .97
        if kind == "ball":
            k.lathe([(b, c), (b, c + (l - c) * .3), (b * .8, c + (l - c) * .7), (b * .4, l * .985), (0, l)], (0, 0, 0), COPPER, sides=s, fine=fine)
        elif kind == "hollow":
            k.lathe([(b, c), (b, c + (l - c) * .35), (b * .72, l), (b * .45, l), (b * .2, l * .90), (0, l * .90)], (0, 0, 0), COPPER, sides=s, fine=fine)
        elif kind == "spire":
            k.lathe([(b, c), (b, c + (l - c) * .25), (b * .62, c + (l - c) * .7), (0, l)], (0, 0, 0), COPPER, sides=s, fine=fine)
    k.lathe([(0, -.0003), (r * .42, -.0003), (r * .45, 0)], (0, 0, 0), CHROME, sides=10, fine=1)
    k.pop()


ROUNDS = [(.0297, .00500, .0045, "hollow"), (.0404, .00480, .0045, "hollow"), (.0324, .0060, .0057, "ball"), (.0650, .0102, .0100, "shell"), (.0574, .0048, .0028, "spire"), (.0711, .0060, .0039, "spire")]


@model("items", "round", 7)
def round_(k, n):
    """A few of each kind loose on a table, and what is left on the floor afterwards."""
    if n == 6:
        for i in range(17):
            l, r, nk, kind = ROUNDS[(0, 0, 4, 0, 2, 3)[i % 6]]
            cartridge(k, (k.r.uniform(-.13, .13), r * (1.09 if kind == "shell" else 1), k.r.uniform(-.10, .10)), k.r.uniform(0, 360), l * (.95 if kind != "spire" else .9), r, nk, "empty" if kind != "shell" else "shell", 0 if i < 9 else 1)
        return
    l, r, nk, kind = ROUNDS[n]
    m = 7 if n < 3 else 5
    up = 1.09 if kind == "shell" else 1.0
    for i in range(m):
        if i < m - 3:                                            # a few in a row, the rest rolled away
            cartridge(k, (-l * .5, r * up, (i - 1.5) * r * 2.25), k.r.uniform(-3, 3), l, r, nk, kind)
        elif i < m - 1:
            cartridge(k, (l * .75 + k.r.uniform(-.004, .01), r * up, (i - m + 2.5) * l * .8), k.r.uniform(30, 150), l, r, nk, kind)
        else:                                                    # one stands
            k.push((l * .15, 0, r * 6.5), (0, 0, 90))
            cartridge(k, (0, 0, 0), 0, l, r, nk, kind)
            k.pop()


@model("items", "holster", 4)
def holster(k, n):
    """Belt leather, a drop leg, a shoulder rig, one for the ankle. They lie on their back."""
    if n == 0:
        m = LEATHER.of("6a4024")
        k.loft([[(x * w, y + h * (1 if q else 0), z) for x, q in ((-1, 0), (1, 0), (1.02, .5), (.8, 1), (-.8, 1), (-1.02, .5))] for z, w, y, h in ((.095, .020, .004, .022), (.03, .026, .004, .028), (-.040, .032, .004, .032), (-.055, .034, .004, .033))], m, caps=False)
        flat(k, [(-.046, -.05), (.046, -.05), (.052, .015), (.044, .085), (-.040, .085), (-.052, .010)], .004, 0, m.shade(.9), bevel=.001)
        k.box((.018, .003, .060), (.0, .034, -.070), m, (18, 0, 0), bevel=.001)
        k.cyl(.0055, .003, (0, .0365, -.048), BRASS, sides=12)
        for s in (-1, 1):
            k.box((.014, .006, .050), (s * .040, .003, -.045), HOLE, bevel=.001, fine=1)
            for i in range(13):
                k.box((.0012, .0008, .0050), (s * (.0445 - i * .0010), .0045, -.040 + i * .0105), PAPER.of("d8c8a0"), (0, s * 5, 0), bevel=0, fine=2)
        return
    if n == 1:
        m = PLASTIC.of("24262a")
        k.box((.135, .008, .165), (0, .004, .02), m, bevel=.003)
        k.box((.060, .036, .150), (0, .026, .030), m.shade(1.15), bevel=.006, taper=(0, 0))
        k.box((.046, .030, .010), (0, .026, -.046), HOLE, bevel=0)
        k.box((.020, .014, .034), (.036, .034, -.020), m, bevel=.003)
        k.box((.050, .005, .20), (0, .0025, -.150), FABRIC.of("2a2c2a"), bevel=.001)
        k.tube([(-.030, .005, -.245), (-.030, .035, -.262), (.030, .035, -.262), (.030, .005, -.245)], .004, FABRIC.of("2a2c2a"), 6, flat=.5)
        for z in (-.020, .060):
            k.tube([(-.065, .004, z), (-.120, .010, z + .01), (-.150, .034, z + .012), (-.095, .058, z + .010), (.095, .058, z + .010), (.150, .034, z + .012), (.120, .010, z + .01), (.065, .004, z)], .014, FABRIC.of("2a2c2a"), 6, flat=.16)
            k.box((.034, .008, .034), (.060, .062, z + .010), m, bevel=.003)
        for x in (-.050, .050):
            for z in (-.045, .085):
                k.screw((x, .0085, z), .005, turn=(0, 0, 0))
        return
    if n == 2:
        m = LEATHER.of("3a2418")
        for s in (-1, 1):
            k.tube([(0, .006, -.020), (s * .070, .005, -.110), (s * .150, .005, -.120), (s * .190, .005, -.040), (s * .180, .005, .060)], [.018, .019, .019, .017, .012], m, 7, flat=.16)
            k.box((.026, .006, .014), (s * .188, .006, -.02), BRASS, bevel=.002, fine=1)
        k.lathe([(0, 0), (.030, 0), (.030, .006), (0, .006)], (0, .004, -.020), m, sides=14)
        k.push((-.180, .002, .120), (0, 72, 0))
        k.box((.062, .034, .150), (0, .017, 0), m, bevel=.008, taper=(0, 0))
        k.box((.050, .024, .006), (0, .018, -.074), HOLE, bevel=0)
        k.box((.018, .003, .070), (0, .036, -.040), m.shade(1.2), bevel=.001)
        k.cyl(.0055, .003, (0, .0385, -.012), BRASS, sides=12, fine=1)
        k.pop()
        for q in (0, 1):
            k.box((.034, .024, .105), (.162 + q * .040, .013, .110), m, (0, 6, 0), bevel=.006)
            k.box((.036, .004, .040), (.162 + q * .040, .026, .080), m.shade(1.2), (0, 6, 0), bevel=.001, fine=1)
        return
    m = FABRIC.of("1c1c20")
    k.lathe([(.056, 0), (.060, .002), (.064, .062), (.060, .064), (.054, .062), (.052, .002)], (0, 0, 0), m, sides=22, squash=(1, .88))
    k.box((.050, .100, .026), (.004, .058, .066), LEATHER.of("26221e"), (-4, 0, 0), bevel=.006)
    k.box((.036, .004, .016), (.004, .108, .062), HOLE, (-4, 0, 0), bevel=0)
    k.box((.012, .055, .004), (.004, .092, .080), LEATHER.of("26221e"), (-4, 0, 0), bevel=.001)
    k.box((.050, .044, .003), (-.058, .034, -.018), RUBBER.shade(1.4), (0, 72, 0), bevel=.001, fine=1)


@model("items", "cleaning_kit", 1)
def cleaning_kit(k, n):
    """A mat with a diagram, rods, brushes, oil, patches, and a tray for the pins that get lost anyway."""
    k.box((.42, .003, .28), (0, .0015, 0), RUBBER.of("3a3e42"), bevel=.001)
    for s in (-1, 1):
        k.box((.40, .0004, .0015), (0, .0032, s * .128), WHITE, bevel=0, fine=1)
        k.box((.0015, .0004, .256), (s * .20, .0032, 0), WHITE, bevel=0, fine=1)
    w = lambda x, z, a, b: k.box((a, .0004, b), (x, .0032, z), WHITE, bevel=0, fine=2)
    for i in range(6):                                           # the drawing of parts, only lines
        w(-.12 + i * .045, -.095, .034, .0012)
        w(-.12 + i * .045, -.080, .034, .0012)
        w(-.137 + i * .045, -.0875, .0012, .015)
    k.text("1. IS IT LOADED?  2. LOOK AGAIN.", .0075, (0, .0034, -.114), WHITE, UP, font=HEAVY, depth=0, fine=1, res=1)
    for i, z in enumerate((-.045, -.030, -.015)):
        rod(k, (-.18, .007, z), (.04, .007, z), .0032, BRASS if i < 2 else STEEL, 8)
        k.lathe([(.0040, 0), (.0040, .010)], (.04, .007, z), BRASS, (0, 0, -90), sides=8, fine=1)
    for i, c in enumerate((BRASS, WHITE, PAINT.of("2a2a2a"))):    # brushes
        x = -.17 + i * .055
        rod(k, (x, .010, .010), (x, .010, .055), .0018, STEEL, 6)
        r = .0045 + i * .0016
        for j in range(8):
            for q in range(3):
                a = TAU * (q / 6 + j * .09)
                dx, dy = math.cos(a) * r, math.sin(a) * r
                rod(k, (x - dx, .010 - dy, .016 + j * .0045), (x + dx, .010 + dy, .016 + j * .0045), .0009, c, 3, fine=0 if j % 2 == 0 else 1)
    k.push((.145, .003, .060))
    k.lathe([(0, 0), (.020, 0), (.021, .003), (.021, .072), (.012, .084), (.010, .086)], (0, 0, 0), PLASTIC.of("d8a020"), sides=18)
    k.lathe([(.011, .086), (.011, .094), (.004, .100), (.0025, .122), (0, .123)], (0, 0, 0), RED, sides=14)
    k.box((.026, .034, .001), (0, .040, .0212), WHITE, bevel=0, fine=1)
    k.text("SLICK", .0080, (0, .046, .0220), RED, font=HEAVY, depth=0, fine=1, res=1)
    k.pop()
    k.box((.070, .007, .050), (.075, .0065, .085), PLASTIC.of("22262a"), bevel=.002)
    k.box((.062, .001, .042), (.075, .0103, .085), HOLE, bevel=0)
    for i in range(6):
        x, z = .055 + k.r.uniform(0, .04), .072 + k.r.uniform(0, .025)
        rod(k, (x, .013, z), (x + k.r.uniform(-.012, .012), .013, z + .012), .0016, STEEL, 6, fine=0 if i < 3 else 1)
    k.tube([(.09 + math.cos(i * 1.25) * .0032, .014 + math.sin(i * 1.25) * .0032, .090 + i * .0005) for i in range(30)], .0005, CHROME, 3, fine=1)
    for i in range(5):
        k.box((.036, .0012, .036), (-.03 + i * .001, .004 + i * .0013, .085), FABRIC.of("e8e4d8"), (0, i * 7, 0), bevel=0, fine=0 if i in (0, 4) else 1)
    lay(k, .10, .09, .006, FABRIC.of("8a2a24"), (-.13, .003, .098), 20)
