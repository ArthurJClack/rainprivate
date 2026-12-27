"""What shops that do things to people or to their laundry have between their walls: doctors, dentists, barbers, laundries, and who sells
vacuum cleaners; and what stands about in cellar passages. Origin on the floor in the middle, front +z; what hangs on a wall: the middle of
its back."""
import math

from kit import A, CARD, CERAMIC, CHROME, FABRIC, KNIT, PAPER, PLASTIC, RUBBER, STEEL, WOOD, ZINC, Mat, glow
from .clinic import caster
from .house import f_
from .rough import WHITE, lay
from .tools import TAU, rod

BLACK = PLASTIC.of("17181a")
CREAM = PLASTIC.of("dfe1da")
FOLDED = ("e4e0d6", "4a6a8a", "a84a3a", "3a5a48", "c8a860", "6a5a78", "8ab0b8", "2a2e38")


def folds(k, x0, x1, top, low, many, m, z=0.0, deep=.038, part=0.0):
    """A curtain along x that falls in folds; part = how much of it hangs slack in the middle."""
    n = many * (6, 4, 2)[k.lod]
    rows = []
    for y, wide in ((top, .6), (top - .2, .85), ((top + low) / 2, 1.0), (low, 1.15)):
        rows.append([(x0 + (x1 - x0) * i / n + .010 * math.sin(i / n * many * TAU * 2), y - part * math.sin(i / n * math.pi) * (1 if y == top else .3),
                      z + deep * wide * math.sin(i / n * many * TAU)) for i in range(n + 1)])
    for flip in (0, 1):
        k.loft([[(x, y, q + .0015 * flip) for x, y, q in (r[::-1] if flip else r)] for r in rows], m, caps=False, close=False, angle=80)


@f_("screen_curtain", 3)
def screen_curtain(k, n):
    """Three wings of cloth on wheels between one patient and the next."""
    c = FABRIC.of(("c4e0da", "c8d6ea", "ecdcb8")[n])
    w = .64
    for i in range(4):
        x = (i - 1.5) * w
        z = .045 if i % 2 else -.045
        rod(k, (x, .10, z), (x, 1.84, z), .014, CHROME, 10)
        k.ball(.019, (x, 1.85, z), CHROME, 10, fine=1)
        if i in (0, 3):
            for s in (-1, 1):
                rod(k, (x, .13, z), (x, .085, z + s * .19), .011, CHROME, 8)
                caster(k, (x, 0, z + s * .19), .034, s > 0)
        else:
            caster(k, (x, 0, z), .034, False)
    for i in range(3):
        z0, z1 = (-.045, .045) if i % 2 == 0 else (.045, -.045)
        x = (i - 1) * w
        turn = -math.degrees(math.atan2(z1 - z0, w))
        k.push((x, 0, 0), (0, turn, 0))
        for y in (1.80, .30):
            rod(k, (-w / 2, y, 0), (w / 2, y, 0), .008, CHROME, 8)
        folds(k, -w / 2 + .02, w / 2 - .02, 1.785, .315, 9, c, deep=.017)
        for j in range(9):
            q = -w / 2 + .03 + j * .073
            k.box((.012, .035, .022), (q, 1.80, 0), WHITE, bevel=.002, fine=1)
        k.pop()


@f_("screen_frosted", 2)
def screen_frosted(k, n):
    """A low wall between two chairs: a panel below, milky glass above, a shelf along the top with what gets left on it."""
    frame = (WOOD.of("c09468"), Mat("paint", "e4e6e4"))[n]
    low = (Mat("paint", "a4ccc8"), WOOD.of("c8a078"))[n]
    w = 1.9
    k.box((w, .10, .07), (0, .05, 0), BLACK, bevel=.004)
    k.box((w - .06, .82, .056), (0, .51, 0), low, bevel=.004)
    for i in range(1, 4):
        for s in (-1, 1):
            k.box((.006, .80, .003), (-w / 2 + w * i / 4, .51, s * .0285), low.shade(.7), bevel=0, fine=1)
    for x in (-w / 2 + .025, 0, w / 2 - .025):
        k.box((.05, 1.72, .07), (x, .96, 0), frame, bevel=.005)
    for y in (.95, 1.82):
        k.box((w, .05, .07), (0, y, 0), frame, bevel=.005)
    for s in (-1, 1):
        k.box((w / 2 - .06, .83, .056), (s * w / 4, 1.385, 0), PLASTIC.of("dcebea", glow=.10), bevel=.002)
        for y in (1.18, 1.30, 1.42):
            for q in (-1, 1):
                k.box((w / 2 - .07, .034, .001), (s * w / 4, y, q * .0286), PLASTIC.of("f4fafa", glow=.16), bevel=0, fine=1)
    k.box((w + .02, .022, .16), (0, 1.856, 0), frame.shade(.92), bevel=.005)
    k.lathe([(0, 0), (.05, 0), (.062, .10), (.055, .105), (0, .09)], (-.62, 1.867, 0), CERAMIC.of("d0785a"), sides=18)
    for i in range(13):
        a = i * 2.4
        r = .05 + .008 * i
        k.tube([(-.62, 1.96, 0), (-.62 + math.cos(a) * r * .6, 2.05 + (i % 4) * .02, math.sin(a) * r * .5), (-.62 + math.cos(a) * r * 1.3, 2.00 + (i % 3) * .025, math.sin(a) * r)],
               [.004, .009, .002], Mat("leaf", ("4d7a3a", "5f8f45", "3d6a34")[i % 3]), 5, flat=.35, fine=0 if i % 2 else 1)


@f_("exam_sink", 2)
def exam_sink(k, n):
    """Wash your hands, take a glove, throw the needle in the red box."""
    w = 1.7
    body = (Mat("paint", "d6dcd8"), WOOD.of("c8a27a"))[n]
    k.box((w, .10, .46), (0, .05, -.02), BLACK, bevel=0)
    k.box((w, .76, .52), (0, .48, 0), body, bevel=.004)
    k.box((w + .02, .04, .56), (0, .88, .01), Mat("stone", "e6e8e4"), bevel=.010)
    k.box((w + .02, .12, .02), (0, .96, -.26), Mat("stone", "e6e8e4"), bevel=.005)
    for i in range(4):
        x = -w / 2 + w * (i + .5) / 4
        k.box((w / 4 - .02, .50, .014), (x, .37, .265), body.shade(1.06), bevel=.004)
        k.box((w / 4 - .02, .18, .014), (x, .73, .265), body.shade(1.06), bevel=.004)
        for y in (.58, .73):
            k.tube([(x - .06, y, .270), (x - .055, y, .295), (x + .055, y, .295), (x + .06, y, .270)], .005, CHROME, 6, fine=1)
    k.lathe([(.17, .0), (.165, .004), (.145, -.02), (.10, -.03), (0, -.032)], (-.45, .912, .03), STEEL, sides=26, squash=(1.15, .85))
    k.lathe([(.185, .0), (.183, .006), (.165, .004)], (-.45, .900, .03), CHROME, sides=26, squash=(1.15, .85))
    k.tube([(-.45, .90, -.17), (-.45, 1.14, -.17), (-.45, 1.20, -.12), (-.45, 1.18, -.03), (-.45, 1.13, -.02)], .011, CHROME, 10)
    for s in (-1, 1):
        k.tube([(-.45 + s * .10, .90, -.17), (-.45 + s * .10, .96, -.17), (-.45 + s * .19, .985, -.10)], .008, CHROME, 8)
    # Along the back: paper towels, gloves, cotton in jars, the red box.
    k.box((.27, .34, .11), (-.45, 1.46, -.21), PLASTIC.of("e8eae6"), bevel=.016)
    k.box((.20, .10, .002), (-.45, 1.28, -.17), PAPER, (8, 0, 0), bevel=0)
    for i in range(3):
        c = ("6a9ac8", "8a6ab0", "5aa88a")[i]
        k.box((.23, .115, .09), (-.05, 1.26 + i * .12, -.225), CARD.of(c), bevel=.003)
        k.soft((.07, .035, .03), (-.05, 1.26 + i * .12, -.178), PLASTIC.of("a8c8e0"), puff=.2, round_=.4, rough=.006, n=5, fine=1)
    for i in range(3):
        x = .22 + i * .13
        k.lathe([(0, 0), (.048, 0), (.05, .15), (.046, .155)], (x, .90, -.13), Mat("chrome", "dfeae6", glass=True), sides=18)
        k.cyl(.052, .022, (x, 1.066, -.13), CHROME, sides=18, bevel=.004)
        k.ball(.012, (x, 1.085, -.13), CHROME, 8, fine=1)
        if i == 0:
            for j in range(9):
                k.ball(.018, (x + math.cos(j * 2.2) * .024, .92 + j * .011, -.13 + math.sin(j * 2.2) * .024), Mat("knit", "f4f4f0"), 7, fine=0 if j > 5 else 1)
        else:
            for j in range(8):
                rod(k, (x + math.cos(j) * .02, .905, -.13 + math.sin(j) * .02), (x + math.cos(j) * .034, 1.03, -.13 + math.sin(j) * .034), .0035, WOOD.of("d8b888") if i == 1 else WHITE, 5, fine=0 if j < 4 else 1)
    k.box((.20, .27, .13), (.70, 1.035, -.15), PLASTIC.of("b8281c"), bevel=.012, taper=(.12, .1))
    k.box((.14, .03, .06), (.70, 1.18, -.15), PLASTIC.of("e8e4dc"), bevel=.006)
    k.box((.13, .09, .002), (.70, 1.05, -.0825), PAPER.of("f0c830"), (-4, 0, 0), bevel=0, fine=1)
    if n == 0:
        k.box((.80, .52, .30), (.38, 1.78, -.13), body, bevel=.004)
        for s in (-1, 1):
            k.box((.385, .49, .012), (.38 + s * .197, 1.78, .025), body.shade(1.06), bevel=.004)
            k.box((.010, .10, .018), (.38 + s * .03, 1.62, .038), CHROME, bevel=.003, fine=1)
    else:
        for y in (1.56, 1.88):
            k.box((.86, .025, .22), (.38, y, -.17), body, bevel=.004)
        for i in range(7):
            k.box((.05, .20 - (i % 3) * .02, .15), (.05 + i * .056, 1.675 - (i % 3) * .01, -.17), CARD.of(FOLDED[(i * 3) % 8]), bevel=.003)
        k.soft((.22, .10, .16), (.66, 1.94, -.16), WHITE, puff=.2, round_=.3, n=5)
        k.box((.20, .09, .14), (.66, 1.62, -.17), CARD.of("d8d4c4"), bevel=.003)


@f_("body_scale", 1)
def body_scale(k, n):
    """The one with the weights one pushes until it is too late, and the rod for how tall."""
    m = PLASTIC.of("e4e6e2")
    k.box((.36, .07, .50), (0, .055, .04), m, bevel=.014)
    k.box((.32, .012, .36), (0, .096, .09), RUBBER, bevel=.004)
    for i in range(8):
        k.box((.30, .004, .008), (0, .104, -.05 + i * .04), RUBBER.shade(1.6), bevel=0, fine=1)
    for x in (-.14, .14):
        for z in (-.16, .24):
            k.cyl(.02, .025, (x, .0125, z), BLACK, sides=10, fine=1)
    k.box((.075, 1.30, .055), (0, .72, -.17), m, bevel=.010)
    k.box((.50, .05, .05), (0, 1.40, -.16), m, bevel=.008)
    for y, x, w in ((1.44, .06, .045), (1.375, -.09, .030)):         # two beams, a weight on each
        k.box((.46, .012, .006), (.0, y, -.128), CHROME, bevel=.001)
        for i in range(17):
            k.box((.0012, .012 if i % 4 == 0 else .007, .001), (-.21 + i * .026, y, -.1245), BLACK, bevel=0, fine=2)
        k.box((w, .05, .026), (x, y - .006, -.122), BLACK, bevel=.005)
    k.cyl(.03, .05, (-.265, 1.405, -.16), CHROME, (0, 0, 90), sides=14)
    rod(k, (0, 1.40, -.19), (0, 2.02, -.19), .009, CHROME, 8)
    k.box((.012, .010, .26), (0, 1.90, -.07), CHROME, bevel=.002)
    for i in range(12):
        k.box((.012, .0015, .002), (0, 1.45 + i * .045, -.180), BLACK, bevel=0, fine=2)


@f_("xray_light", 3)
def xray_light(k, n):
    """Teeth all the way round, a hand, ribs: held up to the light."""
    w, h = ((.74, .40), (.50, .60), (.78, .60))[n]
    k.box((w + .06, h + .08, .07), (0, 0, .035), PLASTIC.of("cfd3d0"), bevel=.008)
    k.box((w, h, .002), (0, 0, .071), glow("dcecf4", 1.1), bevel=0)
    k.box((w, .022, .018), (0, h / 2 - .004, .078), CHROME, bevel=.003)
    k.box((.03, .014, .008), (w / 2 - .03, -h / 2 - .024, .072), BLACK, bevel=.002, fine=1)
    film, bone, pale = Mat("paint", "10181f"), glow("9fb8c4", .55), glow("dcebf0", .9)
    if n == 0:
        k.box((w * .94, h * .80, .001), (0, -.01, .0735), film, bevel=0)
        for row in (0, 1):
            s = 1 if row == 0 else -1
            for i in range(14):
                t = (i - 6.5) / 6.5
                x = t * .29
                y = -.01 + s * .045 - .055 * (1 - t * t) + .015
                big = abs(i - 6.5) > 3
                tw = .040 if big else .031
                k.cut([(-tw / 2, 0), (tw / 2, 0), (tw * .42, s * .036), (tw * .20, s * .082), (0, s * (.045 if big else .088)), (-tw * .20, s * .082), (-tw * .42, s * .036)][::s],
                      .001, (x, y, .0745), pale if i % 5 else bone, (0, 0, -t * 14))
        k.cut([(-.31, .02), (-.27, -.08), (-.16, -.145), (0, -.16), (.16, -.145), (.27, -.08), (.31, .02), (.33, .01), (.29, -.10), (.17, -.165), (0, -.18), (-.17, -.165), (-.29, -.10), (-.33, .01)][::-1],
              .0008, (0, .01, .0742), bone.of(glow=.3))
    elif n == 1:
        k.box((w * .88, h * .90, .001), (0, -.01, .0735), film, bevel=0)
        k.push((0, -.05, .0750))
        for i in range(4):
            x = (i - 1.5) * .045
            a = (i - 1.5) * 7
            y = -.03
            for j, l in enumerate((.095, .058, .038, .026)):
                l *= (.92, 1.0, .95, .78)[i]
                q = math.radians(a)
                mid = (x + math.sin(q) * l / 2, y + math.cos(q) * l / 2)
                k.box((.015 - j * .002, l * .88, .001), (*mid, 0), pale if j % 2 else bone, (0, 0, -a), bevel=0)
                x, y = x + math.sin(q) * l, y + math.cos(q) * l
        x, y = -.075, -.075
        for j, l in enumerate((.07, .05, .036)):
            q = math.radians(-42 + j * 8)
            k.box((.017 - j * .002, l * .88, .001), (x + math.sin(q) * l / 2, y + math.cos(q) * l / 2, 0), bone, (0, 0, math.degrees(-q)), bevel=0)
            x, y = x + math.sin(q) * l, y + math.cos(q) * l
        for i in range(8):
            k.cyl(.013, .001, (-.045 + (i % 4) * .029, -.055 - (i // 4) * .026, 0), pale, (90, 0, 0), sides=8, bevel=0, fine=0 if i % 2 else 1)
        for s in (-1, 1):
            k.box((.026 if s < 0 else .018, .11, .001), (s * .026, -.155, 0), bone, bevel=0)
        k.pop()
    else:
        k.box((w * .92, h * .90, .001), (0, -.01, .0735), film, bevel=0)
        for i in range(13):
            k.box((.034, .024, .001), (0, .21 - i * .035, .0752), pale if i % 2 else bone, bevel=0)
        for i in range(9):
            y = .19 - i * .040
            r = .10 + .075 * math.sin((i + 1.5) / 10 * math.pi)
            for s in (-1, 1):
                k.tube([(s * .018, y, .0746), (s * r * .7, y + .022, .0746), (s * r * 1.15, y - .012, .0746), (s * r * 1.1, y - .055, .0746), (s * r * .62, y - .075, .0746)], .0045, bone, 4, flat=.15)
        for s in (-1, 1):
            k.tube([(s * .02, .215, .0746), (s * .12, .235, .0746), (s * .24, .205, .0746)], .007, pale, 4, flat=.15)
        k.ball(.052, (.028, .02, .0742), glow("6f8894", .35), 14, squash=(1, 1.25, .02))


def pile(k, x, y, z, w, d, many, first, turn=0):
    """Folded laundry, one on the other."""
    for i in range(many):
        q = 1 - .04 * ((i * 7) % 3)
        k.box((w * q, .026, d * q), (x, y + .013 + i * .0265, z), KNIT.of(FOLDED[(first + i * 3) % 8]), (0, turn + (i * 5) % 7 - 3, 0), bevel=.009)
        k.box((w * q + .001, .002, d * q * .98), (x, y + .013 + i * .0265, z + .001), KNIT.of(FOLDED[(first + i * 3) % 8]).shade(.7), (0, turn + (i * 5) % 7 - 3, 0), bevel=0, fine=1)


@f_("sorting_table", 3)
def sorting_table(k, n):
    """Where everybody can see what everybody wears underneath."""
    w = 1.8
    k.box((w, .035, .80), (0, .875, 0), Mat("paint", ("dfe6e4", "e4d8b4", "a8c4cc")[n]), bevel=.010)
    k.box((w + .006, .024, .806), (0, .875, 0), CHROME, bevel=.004)
    k.box((w - .12, .025, .66), (0, .30, 0), ZINC, bevel=.004)
    for x in (-.80, .80):
        for z in (-.33, .33):
            rod(k, (x, .86, z), (x, .02, z), .020, CHROME, 10)
            k.cyl(.027, .02, (x, .010, z), RUBBER, sides=10, fine=1)
    y = .893
    if n == 0:
        pile(k, -.58, y, -.12, .30, .24, 6, 0, 4)
        pile(k, -.20, y, .16, .26, .22, 3, 2, -8)
        lay(k, .52, .40, .035, KNIT.of("4a6a8a"), (.42, y, .02), 10, .8, 10, 8)
    elif n == 1:
        pile(k, .55, y, -.10, .32, .26, 4, 1, -5)
        pile(k, .56, y, .24, .26, .20, 7, 4, 6)
        for i in range(5):                          # socks that have found each other, and one that has not
            k.soft((.055, .05, .10), (-.10 + i * .085, y + .024, .20 + (i % 2) * .05), KNIT.of(FOLDED[(i * 3 + 1) % 8]), (0, i * 40, 0), puff=.4, round_=.6, n=5)
        k.soft((.07, .018, .20), (-.40, y + .009, .10), KNIT.of("a84a3a"), (0, 34, 0), puff=.2, round_=.5, n=5)
    else:
        k.soft((.62, .30, .46), (-.42, y + .185, 0), KNIT.of("e4e0d6"), puff=.4, round_=.7, rough=.03, n=9)
        k.soft((.36, .16, .30), (-.34, y + .34, .06), KNIT.of("6a5a78"), puff=.5, round_=.8, rough=.04, n=7)
        pile(k, .55, y, .02, .30, .24, 5, 5, 3)
    k.lathe([(0, 0), (.065, 0), (.065, .16), (.05, .20), (.024, .22), (.024, .25), (0, .25)], (.10, y, -.27), PLASTIC.of(("e87a2a", "2a6ab0", "3a9a5a")[n]), sides=18, squash=(1.2, .7))
    k.box((.36, .16, .28), (-.40, .395, .05), PLASTIC.of("8ab8c8"), bevel=.012, taper=(-.1, -.1))
    pile(k, -.40, .44, .05, .28, .22, 3, 3)
    k.box((.32, .22, .24), (.38, .425, -.05), CARD.of("e8c040"), (0, 12, 0), bevel=.004)


@f_("laundry_cart", 2)
def laundry_cart(k, n):
    """A wire basket on wheels with a bar to hang shirts from. One wheel wants to go somewhere else."""
    w, d = .80, .50
    for i, y in enumerate((.36, .52, .74)):
        g = .02 * i
        p = [(-w / 2 - g, y, -d / 2 - g), (w / 2 + g, y, -d / 2 - g), (w / 2 + g, y, d / 2 + g), (-w / 2 - g, y, d / 2 + g)]
        k.tube(p, .008 if i == 2 else .005, CHROME, 8, close=True)
    for i in range(11):
        x = -w / 2 + w * i / 10
        for s in (-1, 1):
            rod(k, (x, .36, s * d / 2), (x * 1.05, .74, s * (d / 2 + .04)), .003, CHROME, 5, fine=0 if i % 2 == 0 else 1)
        rod(k, (x, .36, -d / 2), (x, .36, d / 2), .003, CHROME, 5, fine=0 if i % 2 == 0 else 1)
    for i in range(1, 7):
        z = -d / 2 + d * i / 7
        for s in (-1, 1):
            rod(k, (s * w / 2, .36, z), (s * (w / 2 + .04), .74, z * 1.08), .003, CHROME, 5, fine=0 if i % 2 == 0 else 1)
    for x in (-w / 2 + .03, w / 2 - .03):
        for z in (-d / 2 + .03, d / 2 - .03):
            rod(k, (x, .36, z), (x, .13, z), .010, CHROME, 8)
            caster(k, (x, 0, z), .055, False)
    for s in (-1, 1):
        rod(k, (s * (w / 2 + .02), .36, 0), (s * (w / 2 + .02), 1.74, 0), .011, CHROME, 8)
    rod(k, (-w / 2 - .02, 1.74, 0), (w / 2 + .02, 1.74, 0), .011, CHROME, 8)
    if n == 0:
        k.soft((.60, .30, .36), (0, .58, 0), KNIT.of("8ab0b8"), puff=.35, round_=.6, rough=.03, n=9)
        k.soft((.34, .18, .30), (.12, .74, .02), KNIT.of("a84a3a"), puff=.5, round_=.7, rough=.04, n=7)
        k.soft((.09, .24, .05), (-.26, .68, .27), KNIT.of("e4e0d6"), (8, 0, 6), puff=.3, round_=.5, n=5)
    else:
        for i in range(3):
            x = -.20 + i * .19
            k.tube([(x, 1.755, 0), (x, 1.79, .0), (x, 1.76, .02), (x, 1.70, 0)], .003, STEEL, 5, fine=1)
            k.loft([[(x + c * .022 * g, y, q * .20 * g) for c, q in ((1, -1), (1.4, 0), (1, 1), (-1, 1), (-1.4, 0), (-1, -1))]
                    for y, g in ((1.70, .30), (1.62, 1.0), (1.40, .92), (1.02, 1.0))], KNIT.of(FOLDED[(i * 2 + 1) % 8]), angle=60)


@f_("vacuum_row", 3)
def vacuum_row(k, n):
    """This year's, last year's, and the one your aunt had, on a step with carpet."""
    w = 1.8
    k.box((w, .16, .62), (0, .08, 0), WOOD.of("7a5232"), bevel=.006)
    k.box((w - .02, .014, .60), (0, .165, 0), Mat("carpet", ("5a2a30", "2a3a4a", "4a4a34")[n]), bevel=.004)
    colors = (("a82a2a", "2a5a8a", "c8b048", "3a7a5a"), ("d8602a", "e4e4e0", "6a3a7a", "2a8a9a"), ("c8b8a0", "a82a4a", "3a3e46", "7a9a4a"))[n]
    for i, c in enumerate(colors):
        x = -.66 + i * .44
        m = PLASTIC.of(c)
        k.push((x, .172, .03 + (i % 2) * .03), (0, (i * 23) % 17 - 8, 0))
        if (i + n) % 3 == 2:                                          # one that is pulled about by its hose
            k.soft((.27, .24, .40), (0, .15, .02), m, puff=.4, round_=.5, n=8)
            k.box((.20, .02, .26), (0, .275, .0), BLACK, bevel=.008)
            for s in (-1, 1):
                k.cyl(.085, .04, (s * .15, .085, -.08), BLACK, (0, 0, 90), sides=18)
                k.cyl(.045, .045, (s * .15, .085, -.08), CHROME, (0, 0, 90), sides=14, fine=1)
            k.tube([(0, .20, .21), (.0, .32, .24), (.12, .55, .10), (.13, .82, -.05), (.05, .95, -.10)], .020, BLACK, 9)
            rod(k, (.05, .95, -.10), (.02, .05, -.18), .015, CHROME, 8)
            k.box((.24, .035, .08), (.02, .02, -.18), BLACK, bevel=.008)
        else:                                                         # upright
            k.box((.31, .10, .24), (0, .055, .12), m, bevel=.028)
            k.box((.27, .022, .012), (0, .06, .243), glow("fff0c0", .8) if i == 0 else CHROME, bevel=.003)
            for s in (-1, 1):
                k.cyl(.045, .025, (s * .13, .045, -.03), BLACK, (0, 0, 90), sides=14)
            k.push((0, .09, .02), (-13, 0, 0))
            k.lathe([(0, 0), (.07, 0), (.095, .07), (.10, .30), (.08, .50), (.03, .56), (.016, .57)], (0, 0, 0), KNIT.of(c).shade(.8) if i % 2 else m.shade(.85), sides=20, squash=(1, .8))
            k.lathe([(.102, .16), (.103, .20), (.103, .24)], (0, 0, 0), CHROME, sides=20, squash=(1, .8), fine=1)
            rod(k, (0, .55, 0), (0, .90, 0), .013, CHROME, 8)
            k.tube([(0, .89, 0), (0, .98, -.03), (0, 1.04, .02), (0, .98, .06), (0, .90, .02)], .013, BLACK, 8)
            k.tube([(.02, .85, .015), (.07, .60, .05), (.09, .30, .08), (.05, .06, .08)], .004, BLACK, 5, fine=1)
            k.pop()
        k.box((.07, .045, .002), (.05, .125, .245), PAPER.of("f0d040"), (-12, 0, 0), bevel=0)
        k.box((.045, .010, .001), (.05, .127, .247), Mat("paint", "a82a2a"), (-12, 0, 0), bevel=0, fine=1)
        k.pop()


@f_("shampoo_bowl", 2)
def shampoo_bowl(k, n):
    """Lean back. A seat, a bowl with a dent for the neck, a hose, the ceiling to look at."""
    v = Mat("vinyl", ("6a2a2a", "26282c")[n])
    k.box((.66, .62, .34), (0, .31, -.42), PLASTIC.of("26282a"), bevel=.012)
    k.lathe([(0, -.03), (.12, -.025), (.21, .05), (.25, .14), (.262, .145), (.262, .13), (.22, .03), (.13, -.06), (0, -.07)], (0, .80, -.36), CERAMIC.of(("eeeee8", "202226")[n]), sides=30, squash=(1, .92))
    k.box((.20, .24, .16), (0, .68, -.40), CERAMIC.of(("eeeee8", "202226")[n]), bevel=.03)
    k.soft((.22, .07, .09), (0, .955, -.13), RUBBER, puff=.4, round_=.6, n=5)
    k.tube([(.12, .93, -.52), (.12, 1.05, -.52), (.10, 1.08, -.46), (.06, 1.06, -.42)], .010, CHROME, 8)
    k.tube([(-.13, .93, -.52), (-.16, 1.06, -.50), (-.20, .90, -.40), (-.16, .92, -.36)], .009, CHROME, 7)
    k.cyl(.025, .05, (-.13, .95, -.34), BLACK, (60, 0, 20), sides=12)
    k.soft((.52, .15, .50), (0, .42, .18), v, puff=.2, round_=.25, n=7)
    k.push((0, .50, -.05), (-24, 0, 0))
    k.soft((.52, .50, .12), (0, .22, 0), v, puff=.2, round_=.25, n=7)
    k.pop()
    k.push((0, .40, .42), (32, 0, 0))
    k.soft((.46, .10, .36), (0, -.02, .14), v, puff=.2, round_=.25, n=6)
    k.pop()
    for s in (-1, 1):
        k.box((.06, .045, .40), (s * .30, .64, .12), BLACK, bevel=.014)
        k.tube([(s * .30, .63, .26), (s * .30, .40, .28), (s * .24, .34, .24)], .013, CHROME, 8)
    k.cyl(.05, .34, (0, .18, .16), CHROME, sides=16)
    k.lathe([(0, .0), (.25, 0), (.24, .025), (.07, .045), (0, .045)], (0, 0, .16), CHROME, sides=26)


@f_("hair_shelf", 2)
def hair_shelf(k, n):
    """Everything they say you need now that you are here."""
    w = 1.2
    for x in (-w / 2 + .02, w / 2 - .02):
        k.box((.035, 1.45, .40), (x, .725, 0), Mat("paint", "1c1d20"), bevel=.004)
    for i, y in enumerate((.12, .48, .84, 1.18, 1.44)):
        k.box((w - .04, .022, .40), (0, y, 0), WOOD.of("9a6a40"), bevel=.004)
        if i == 4:
            break
        for s in (-1, 1):
            c = ("d8a81c", "3a6a8a", "b83a5a", "e4e0d6", "2a2c30", "5a8a6a")
            for j in range(9):
                x = -.50 + j * .125
                g = c[(j // 3 + i * 2 + (s > 0) + n) % 6]
                h = .20 - .03 * ((j // 3 + i) % 3)
                if (j + i * 3 + s) % 11 == 0:
                    continue                                          # sold
                if (i + j // 3) % 3 == 0:
                    k.cyl(.042, .055, (x, y + .040, s * .13), PLASTIC.of(g), sides=10, bevel=0)
                    k.cyl(.044, .018, (x, y + .077, s * .13), CHROME, sides=10, bevel=0, fine=1)
                else:
                    k.lathe([(0, 0), (.031, 0), (.033, h * .7), (.014, h * .82), (.014, h * .9), (.018, h * .9), (.018, h), (0, h)], (x, y + .011, s * .13), PLASTIC.of(g), sides=8)
                    k.box((.040, h * .32, .002), (x, y + .011 + h * .38, s * .1635), PAPER, bevel=0, fine=1)
    k.lathe([(0, 0), (.06, 0), (.05, .02), (.05, .03)], (-.3, 1.451, 0), CHROME, sides=16)
    k.box((.32, .22, .012), (.2, 1.57, 0), PAPER.of("f0ece0"), (-6, 0, 0), bevel=.002)
    k.tube([(.12, 1.52, .009), (.17, 1.62, .0), (.22, 1.55, .008), (.28, 1.61, .001)], .006, Mat("paint", "b83a5a"), 5, flat=.2, fine=1)


@f_("folded_chairs", 2)
def folded_chairs(k, n):
    """Chairs from every party since the place opened, on a cart, and a table with its legs in."""
    c = Mat("paint", ("8a8478", "5a6a5a")[n])
    k.box((1.10, .04, .46), (0, .13, 0), ZINC, bevel=.006)
    for x in (-.46, .46):
        for z in (-.17, .17):
            caster(k, (x, 0, z), .05, False)
        k.tube([(x * 1.17, .15, -.20), (x * 1.17, 1.12, -.20), (x * 1.17, 1.12, .20), (x * 1.17, .15, .20)], .014, ZINC, 8)
    for i in range(7 if n == 0 else 5):
        x = -.42 + i * .085
        k.push((x, .15, 0), (0, 90, -5))
        for s in (-1, 1):
            k.tube([(s * .19, 0, 0), (s * .20, .46, .006), (s * .19, .86, .0), (s * .15, .93, 0), (0, .95, 0)], .011, c, 7)
        k.box((.36, .17, .014), (0, .81, .0), c, bevel=.010)
        k.box((.36, .36, .018), (0, .36, .022), c.shade(.93), bevel=.010)
        k.pop()
    k.push((.36, .15, 0), (0, 0, 7))
    k.box((.045, .74, .44), (0, .37, 0), PLASTIC.of("d8d4c8"), bevel=.010)
    k.box((.012, .56, .30), (.028, .37, 0), STEEL, bevel=.004)
    k.pop()


@f_("recycling", 2)
def recycling(k, n):
    """Flattened cartons tied up with string, bottles in a crate, a wheeled bin nobody wants to look into."""
    k.push((-.36, 0, 0))
    g = PLASTIC.of(("2a5a8a", "3a6a3a")[n])
    k.box((.50, .84, .54), (0, .53, 0), g, bevel=.03, taper=(-.12, -.12))
    k.box((.58, .05, .64), (0, .975, .01), g.shade(.85), (-3, 0, 0), bevel=.02)
    k.box((.56, .04, .05), (0, .93, -.31), g, bevel=.012)
    for s in (-1, 1):
        k.cyl(.10, .05, (s * .21, .10, -.22), RUBBER, (0, 0, 90), sides=18)
    k.tube([(-.10, .62, .292), (0, .74, .296), (.10, .62, .291), (-.10, .62, .292)], .010, WHITE, 5, flat=.15, fine=1)
    k.pop()
    k.push((.28, 0, -.10), (-9, 0, 0))
    for i in range(8):
        k.box((.62 - (i * 5 % 4) * .05, .84 - (i * 3 % 5) * .07, .018), (.01 * (i % 3), .42 - (i * 3 % 5) * .035, i * .022), CARD.of(("b98f5f", "a87e50", "c49a6a")[i % 3]), (0, 0, (i * 7) % 5 - 2), bevel=.003)
    for x in (-.16, .16):
        k.box((.006, .60, .19), (x, .34, .078), PAPER.of("e8dcc0"), bevel=.001)
    k.pop()
    k.push((.34, 0, .28), (0, 8, 0))
    for y in (.05, .15, .25):
        for s in (-1, 1):
            k.box((.44, .05, .012), (0, y, s * .14), PLASTIC.of("a83a2a"), bevel=.003)
            k.box((.012, .05, .28), (s * .22, y, 0), PLASTIC.of("a83a2a"), bevel=.003)
    k.box((.43, .012, .27), (0, .02, 0), PLASTIC.of("a83a2a"), bevel=.002)
    for i in range(10):
        if i == 7 - n * 4:
            continue
        x, z = -.17 + (i % 5) * .085, -.06 + (i // 5) * .12
        k.lathe([(0, 0), (.032, 0), (.033, .15), (.013, .21), (.013, .27), (0, .27)], (x, .03, z), Mat("chrome", ("4a6a2a", "7a4a1c", "a8c0b8")[(i + n) % 3]), sides=10)
    k.pop()


@f_("sump", 1)
def sump(k, n):
    """What keeps the cellar a cellar: a pit with a lid, a pump, a pipe to somewhere else."""
    k.cyl(.27, .03, (0, .015, .06), PLASTIC.of("26282a"), sides=28, bevel=.006)
    for i in range(6):
        a = TAU * i / 6
        k.bolt((math.cos(a) * .24, .033, .06 + math.sin(a) * .24), .010, STEEL)
    k.cyl(.10, .30, (-.05, .18, .08), Mat("cast", "3a5a48"), sides=20, bevel=.014)
    k.lathe([(.09, 0), (.07, .05), (.02, .07), (0, .07)], (-.05, .33, .08), Mat("cast", "3a5a48"), sides=20)
    for i in range(10):
        a = TAU * i / 10
        k.box((.008, .22, .016), (-.05 + math.cos(a) * .104, .18, .08 + math.sin(a) * .104), Mat("cast", "3a5a48"), (0, -math.degrees(a), 0), bevel=.002, fine=1)
    k.tube([(.13, .02, .06), (.13, .72, .0), (.13, 1.30, -.13), (.13, 2.05, -.13)], .030, PLASTIC.of("e0ddd2"), 12)
    k.cyl(.042, .09, (.13, .78, -.01), PLASTIC.of("e0ddd2"), (-14, 0, 0), sides=14, fine=1)
    k.cyl(.040, .07, (.13, 1.30, -.13), Mat("cast", "a82a1c"), sides=14)
    k.tube([(.10, 1.33, -.09), (.13, 1.35, -.05), (.16, 1.33, -.09)], .007, Mat("cast", "a82a1c"), 6, fine=1)
    k.tube([(-.05, .40, .08), (-.10, .70, .0), (-.22, 1.10, -.15), (-.22, 1.42, -.165)], .006, BLACK, 6)
    k.box((.10, .15, .05), (-.22, 1.48, -.165), ZINC, bevel=.005)
    k.ball(.055, (.17, .06, .20), Mat("paint", "d8602a"), 14, squash=(1, .8, 1))
    k.box((.72, .004, .50), (0, .002, .08), Mat("concrete", "5a5a56"), bevel=0, fine=0)


@f_("gas_meters", 2)
def gas_meters(k, n):
    """One for every tenant there ever was, turning at its own pace."""
    many = 3 - n
    rod(k, (-.62, .36, .10), (.62, .36, .10), .024, Mat("paint", "c8a02a"), 10)
    for i in range(many):
        x = (i - (many - 1) / 2) * .40
        for s in (-1, 1):
            rod(k, (x + s * .07, .36 if s < 0 else .16, .10), (x + s * .07, .10, .10), .015, Mat("paint", "c8a02a"), 8)
        k.cyl(.026, .05, (x - .07, .24, .10), Mat("cast", "8a3a2a"), sides=10)
        k.box((.05, .010, .016), (x - .07, .24, .135), STEEL, (0, 0, 90 if i == 1 else 0), bevel=.002)
        k.box((.25, .23, .15), (x, -.01, .10), PLASTIC.of("a8aca8"), bevel=.030)
        k.lathe([(.10, 0), (.10, .02), (.085, .03), (0, .03)], (x, -.02, .172), PLASTIC.of("9a9e9a"), (90, 0, 0), sides=22)
        k.box((.13, .055, .012), (x, .055, .180), PLASTIC.of("d8dcd8"), bevel=.004)
        for j in range(5):
            k.box((.018, .028, .002), (x - .044 + j * .022, .055, .1868), Mat("paint", "101214" if j < 4 else "a82a1c"), bevel=0, fine=1)
            k.box((.007, .018, .001), (x - .044 + j * .022, .055, .1882), WHITE, bevel=0, fine=2)
        k.box((.07, .035, .001), (x, -.075, .2030), PAPER.of("f0c830" if i % 2 else "efeadc"), (0, 0, 3), bevel=0, fine=1)
        k.tube([(x + .07, .16, .10), (x + .14, .20, .10), (x + .14, .48, .07), (x + .14, .52, .02)], .013, Mat("paint", "c8a02a"), 8)


@f_("tooth_model", 1)
def tooth_model(k, n):
    """Bigger than it needs to be. The brush too."""
    k.box((.20, .02, .13), (0, .01, 0), WOOD.of("7a5232"), bevel=.004)
    for s in (-1, 1):
        for q in (-1, 1):
            k.tube([(s * .028, .13, q * .020), (s * .036, .08, q * .026), (s * .024, .022, q * .018)], [.026, .020, .006], CERAMIC.of("efe2c4"), 9)
    k.soft((.115, .085, .095), (0, .165, 0), CERAMIC.of("f6f4ee"), puff=.35, round_=.5, n=8)
    for s in (-1, 1):
        for q in (-1, 1):
            k.ball(.025, (s * .028, .200, q * .022), CERAMIC.of("f6f4ee"), 10, squash=(1, .7, 1))
    k.push((.15, .012, .03), (0, 0, -12))
    k.box((.020, .30, .013), (0, .15, 0), PLASTIC.of("2a8a9a"), bevel=.005)
    k.box((.020, .075, .030), (0, .27, .020), PLASTIC.of("f0f2f0"), bevel=.003)
    k.pop()
