"""What hangs, lies and stands about: a model for the rows of data/interiors/decor.json that had none.
Walls: the wall is z = 0, the middle at eye height is y = 0. Floors: y = 0. Counters: front = +z here, the row turns it to
the customers. Ceilings: y = 0 is the ceiling, everything hangs below."""
import math

from kit import B, CARD, CAST, CHROME, CLOTH, CONCRETE, FABRIC, GLASS, LEATHER, PAINT, PAPER, PLASTIC, ROOMWOOD, RUBBER, STEEL, WOOD, ZINC, Mat, glow
from .goods import bottle, can
from .guns import HOLE
from .outside import YELLOW
from .rough import WHITE, lay
from .shops import BLACK, RED, f_
from .things import shoe
from .tools import BRASS, HEAVY, SANS, TAU, musical, rod, toy

HAND = "C:/Windows/Fonts/segoeprb.ttf"
FLOOR = (-90, 0, 0)


def tape_(k, x, y, z, turn=0, fine=2):
    k.box((.045, .016, .0006), (x, y, z), PAPER.of("d8c98a"), (0, 0, turn), bevel=0, fine=fine)


def frame(k, w, h, x, y, name, mat, t=.022, deep=.022, mount=.0, turn=0):
    """A picture with a mount, behind glass."""
    k.push((x, y, 0), (0, 0, turn))
    k.box((w, h, .006), (0, 0, .004), HOLE, bevel=0)
    for s in (-1, 1):
        k.box((t, h, deep), (s * (w - t) / 2, 0, deep / 2), mat, bevel=.003)
        k.box((w - t * 2, t, deep), (0, s * (h - t) / 2, deep / 2), mat, bevel=.003)
    a, b = w - t * 2, h - t * 2
    if mount:
        k.box((a, b, .002), (0, 0, .009), PAPER, bevel=0, fine=2)
    k.pane(a - mount * 2, b - mount * 2, (0, 0, .0112), name, gloss=.6)
    k.pop()


# ------------------------------------------------------------------------------------------------------------- on the wall
@f_("family", 2)
def family(k, n):
    """Everyone, in frames that don't match."""
    w = (WOOD.of("4a2c18"), BLACK, WOOD.of("a87a48"), BRASS)
    at = ((-.32, .10, .26, .32, 0), (0, .02, .30, .24, 1), (.30, .14, .24, .24, 2), (.28, -.16, .24, .30, 1), (-.05, -.22, .24, .20, 3), (-.33, -.20, .20, .16, 2))
    names = ("photo", "paint_land", "news_2", "paint_orca", "diploma", "photo") if n == 0 else ("paint_abstract", "photo", "paint_orca", "poster_3", "paint_land", "map")
    for i, (x, y, a, b, c) in enumerate(at):
        frame(k, a, b, x, y, names[i], w[(c + n) % 4], .018, .020, .022, k.r.uniform(-1.6, 1.6))


@f_("calendar", 2)
def calendar(k, n):
    """Still on last month."""
    k.box((.30, .22, .004), (0, .115, .004), PAPER, bevel=0)
    k.pane(.29, .21, (0, .115, .0066), ("paint_orca", "paint_land")[n], gloss=.5)
    k.box((.30, .22, .006), (0, -.110, .004), PAPER, bevel=0)
    k.pane(.29, .21, (0, -.110, .0076), "calendar")
    for i in range(18):
        k.tube([(-.136 + i * .016, -.004, .008), (-.136 + i * .016, .003, .013), (-.136 + i * .016, .010, .008)], .0012, STEEL, 4, fine=1)
    k.lathe([(0, .010), (.006, .008), (.004, 0)], (0, .215, 0), CHROME, (90, 0, 0), sides=8, fine=1)
    k.tube([(.05, -.085, .009), (.068, -.075, .009), (.085, -.088, .009), (.070, -.102, .009), (.05, -.090, .009)], .0014, RED, 4, fine=1)


@f_("pennants", 3)
def pennants(k, n):
    """HERONS, GULLS, and a year nobody has forgiven."""
    sets = ((("HERONS", "1c3a6a"), ("PORT HALLOWAY", "7a1c1c"), ("DOCKERS", "24483e")), (("GULLS", "2a6a8a"), ("HERONS", "1c3a6a"), ("BOWLING '88", "8a5a1c")), (("DOCKERS", "24483e"), ("ST. OSWIN", "5a1c3a"), ("CHAMPS 1979", "b08a1c")))[n]
    for i, (t, c) in enumerate(sets):
        m = FABRIC.of(c)
        k.push(((-.04, .02, -.05)[i], .19 - i * .24, .004), (0, 0, (3, -4, 2)[i]))
        a, b = .40, .10
        k.cut([(-a, b), (-a, -b), (a, 0)], .003, (0, 0, 0), m, bevel=0)
        k.box((.030, b * 2 + .006, .005), (-a + .012, 0, 0), WHITE, bevel=.001)
        k.text(t, .095 if len(t) < 9 else .066, (-.115, 0, .0025), WHITE, font=HEAVY, depth=0, width=.44, res=2)
        for y in (-.06, .06):
            k.tube([(-a, y, 0), (-a - .035, y - .025, .002)], .003, WHITE, 4, fine=1)
        k.lathe([(0, .006), (.005, .004), (.003, 0)], (-a + .012, b - .02, .003), BRASS, (90, 0, 0), sides=7, fine=1)
        k.pop()


@f_("sale", 4)
def sale(k, n):
    """Everything must go. It has been going since spring."""
    if n == 0:
        k.box((.80, .50, .003), (0, 0, .004), PAPER, bevel=0)
        k.pane(.79, .49, (0, 0, .0062), "sale")
        for s in (-1, 1):
            tape_(k, s * .37, .24, .0068, s * 40)
    elif n == 1:
        k.box((.62, .50, .003), (0, 0, .004), YELLOW, (0, 0, -3), bevel=0)
        k.text("2 FOR 1", .17, (0, .10, .0062), RED, (0, 0, -3), font=HEAVY, depth=0, width=.54, res=2)
        k.text("or 1 for 1", .070, (.01, -.07, .0062), BLACK, (0, 0, -3), font=HAND, depth=0, res=1)
        k.text("ask Dale", .045, (.02, -.17, .0062), BLACK, (0, 0, -3), font=HAND, depth=0, fine=1, res=1)
        for x, y in ((-.29, .24), (.28, .22), (-.31, -.21), (.29, -.24)):
            tape_(k, x, y, .0068, 45 if x * y > 0 else -45)
    elif n == 2:                                              # a star out of card
        o = [(math.cos(TAU * i / 32) * (.29 if i % 2 else .23) * 1.25, math.sin(TAU * i / 32) * (.29 if i % 2 else .23)) for i in range(32)]
        k.cut(o, .004, (0, 0, .006), PAINT.of("d8381c"), bevel=0)
        k.text("LAST", .13, (0, .07, .0085), WHITE, (0, 0, 6), font=HEAVY, depth=0, res=2)
        k.text("CHANCE*", .085, (.01, -.045, .0085), YELLOW, (0, 0, 6), font=HEAVY, depth=0, res=2)
        k.text("*there will be others", .026, (.02, -.125, .0085), WHITE, (0, 0, 6), font=SANS, depth=0, fine=1, res=1)
    else:                                                     # three cards on a string
        k.tube([(-.42, .20, .008), (-.14, .165, .012), (.14, .165, .012), (.42, .20, .008)], .002, FABRIC.of("d8d0b8"), 4)
        for i, (t, c) in enumerate((("NEW", "2a7a4a"), ("OLD", "2456a8"), ("OK", "b8281c"))):
            x = -.27 + i * .27
            k.push((x, .005 + (.012 if i == 1 else .02), .012), (0, 0, (4, -2, -5)[i]))
            k.box((.21, .29, .002), (0, 0, 0), PAINT.of(c), bevel=0)
            k.box((.18, .10, .001), (0, -.075, .0015), PAPER, bevel=0, fine=1)
            k.text(t, .080, (0, .045, .0015), WHITE, font=HEAVY, depth=0, width=.18, res=2)
            k.text(("$4.99", "$2.99", "free")[i], .055, (0, -.075, .0026), BLACK, font=HAND, depth=0, fine=1, res=1)
            k.box((.012, .030, .008), (0, .150, 0), WOOD.of("c8a070"), bevel=.001, fine=1)
            k.pop()


def chalk(k, w, h, title, rows, y0=.0):
    k.box((w, h, .012), (0, y0, .008), PAINT.of("1e2422"), bevel=0)
    for s in (-1, 1):
        k.box((.030, h + .030, .024), (s * w / 2, y0, .012), ROOMWOOD, bevel=.004)
        k.box((w + .030, .030, .024), (0, y0 + s * h / 2, .012), ROOMWOOD, bevel=.004)
    c = PAINT.of("e8e8e0")
    k.text(title, .060, (0, y0 + h / 2 - .075, .0146), PAINT.of("e8c860"), font=HAND, depth=0, width=w - .10, res=1)
    k.box((w * .7, .003, .0004), (0, y0 + h / 2 - .120, .0146), c, (0, 0, .6), bevel=0, fine=1)
    gap = (h - .20) / len(rows)
    for i, (a, b) in enumerate(rows):
        yy = y0 + h / 2 - .155 - i * gap
        k.text(a, .032, (-w / 2 + .035, yy, .0146), c, font=HAND, depth=0, align="LEFT", fine=1, res=1)
        k.text(b, .034, (w / 2 - .035, yy, .0146), PAINT.of("e89a8a"), font=HAND, depth=0, align="RIGHT", fine=1, res=1)
    k.box((w * .8, .012, .035), (0, y0 - h / 2 - .020, .022), ROOMWOOD, bevel=.002, fine=1)
    for i, q in enumerate(("e8e8e0", "e8c860", "8ab0d8")):
        rod(k, (-.10 + i * .07, y0 - h / 2 - .010, .024), (-.055 + i * .07, y0 - h / 2 - .010, .030), .005, PAPER.of(q), 6, fine=1)


@f_("price_list", 3)
def price_list(k, n):
    chalk(k, .58, .84, *((("PRICES", (("small", "$8"), ("large", "$14"), ("very large", "$22"), ("with advice", "$10"), ("without", "$25"), ("regulars", "ask"))),
        ("TODAY", (("wash", "$3"), ("dry", "$2"), ("fold", "$6"), ("lost sock", "sorry"), ("change", "at the till"), ("credit", "no"))),
        ("SERVICES", (("quick", "$15"), ("proper", "$30"), ("under 12", "$9"), ("over 80", "$9"), ("touch-up", "$12"), ("fixing yours", "$45"))))[n]))


@f_("safety_sign", 4)
def safety_sign(k, n):
    """Accidents: nobody has changed the number in a while."""
    if n == 0:
        k.box((.60, .42, .006), (0, 0, .005), PAINT.of("ecece4"), bevel=.001)
        k.box((.58, .11, .001), (0, .145, .0086), PAINT.of("2a7a4a"), bevel=0)
        k.text("SAFETY FIRST", .070, (0, .145, .0094), WHITE, font=HEAVY, depth=0, res=2, width=.52)
        k.text("DAYS SINCE LAST ACCIDENT", .030, (0, .055, .0084), BLACK, font=HEAVY, depth=0, fine=1, res=1, width=.52)
        k.box((.20, .15, .010), (0, -.055, .012), BLACK, bevel=.002)
        k.text("3", .13, (0, -.055, .0175), YELLOW, font=HEAVY, depth=0, res=2)
        k.text("previous record: 11", .022, (0, -.165, .0084), BLACK, font=HAND, depth=0, fine=1, res=1)
    elif n == 1:
        for i, p in enumerate(("danger", "flammable")):
            k.box((.28, .28, .004), (-.15 + i * .30, 0, .004), WHITE, bevel=0)
            k.pane(.275, .275, (-.15 + i * .30, 0, .0066), p, gloss=.5)
    elif n == 2:
        k.box((.60, .42, .006), (0, 0, .005), YELLOW, bevel=.001)
        k.box((.58, .10, .001), (0, .145, .0086), BLACK, bevel=0)
        k.text("CAUTION", .075, (0, .145, .0094), YELLOW, font=HEAVY, depth=0, res=2)
        k.text("LIFT WITH YOUR LEGS", .042, (0, .040, .0084), BLACK, font=HEAVY, depth=0, res=1, width=.52)
        k.text("OR WITH SOMEBODY ELSE'S", .042, (0, -.025, .0084), BLACK, font=HEAVY, depth=0, fine=1, res=1, width=.52)
        k.ball(.018, (-.02, -.085, .010), BLACK, 9, squash=(1, 1, .2), fine=1)
        k.tube([(-.02, -.105, .009), (-.03, -.145, .009), (.0, -.155, .009), (-.01, -.185, .009)], .007, BLACK, 5, fine=1, flat=.4)
        k.box((.07, .05, .002), (.055, -.125, .009), BLACK, bevel=0, fine=1)
    else:
        k.box((.60, .42, .006), (0, 0, .005), PAINT.of("ecece4"), bevel=.001)
        k.box((.58, .10, .001), (0, .145, .0086), PAINT.of("2456a8"), bevel=0)
        k.text("NOTICE", .075, (0, .145, .0094), WHITE, font=HEAVY, depth=0, res=2)
        for i, t in enumerate(("EMPLOYEES MUST WASH HANDS.", "CUSTOMERS MAY.", "DALE MUST WASH TWICE.")):
            k.text(t, .034, (0, .045 - i * .065, .0084), BLACK, font=HEAVY, depth=0, fine=0 if i == 0 else 1, res=1, width=.54 if i == 0 else .40)
    for x in (-.28, .28):
        for y in (-.19, .19):
            k.screw((x if n != 1 else x * .98, y if n != 1 else y * .6, .009), .005, STEEL, fine=1)


@f_("eye_chart", 1)
def eye_chart(k, n):
    k.box((.40, .70, .004), (0, 0, .004), PAPER, bevel=0)
    k.pane(.39, .69, (0, 0, .0066), "exam_chart")
    for y in (-.355, .355):
        rod(k, (-.21, y, .010), (.21, y, .010), .008, BLACK, 8)
    k.tube([(-.12, .36, .010), (0, .43, .004), (.12, .36, .010)], .0018, FABRIC.of("d8d0b8"), 4, fine=1)


def small_plant(k, x, y, z, s=1.0, pot="b8683a", kind=0):
    k.lathe([(0, 0), (.036 * s, 0), (.047 * s, .070 * s), (.053 * s, .070 * s), (.053 * s, .084 * s), (.046 * s, .084 * s), (.044 * s, .074 * s), (0, .074 * s)], (x, y, z), Mat("ceramic", pot), sides=16)
    if kind == 0:                                             # leaves that hang
        for i in range(13):
            a = i * 2.4
            r, c, q = k.r.uniform(.05, .10) * s, math.cos(a), math.sin(a)
            h = y + (.10 + .07 * (i % 3)) * s
            k.tube([(x, y + .07 * s, z), (x + c * r * .5, h, z + q * r * .5), (x + c * r, h - .01 * s, z + q * r), (x + c * r * 1.35, h - .045 * s, z + q * r * 1.35)], [.002, .010 * s, .017 * s, .002], PAINT.of(("3f7a34", "2f6a2c", "578a3c")[i % 3]), 5, flat=.18, fine=0 if i < 7 else 1)
    else:                                                     # a cactus with one arm up
        m = PAINT.of("4a7a3c")
        k.lathe([(.020 * s, 0), (.027 * s, .03 * s), (.028 * s, .11 * s), (.020 * s, .135 * s), (0, .143 * s)], (x, y + .070 * s, z), m, sides=12)
        k.tube([(x + .02 * s, y + .12 * s, z), (x + .055 * s, y + .125 * s, z), (x + .058 * s, y + .17 * s, z)], [.012 * s, .014 * s, .008 * s], m, 8)
        k.ball(.010 * s, (x, y + .215 * s, z), PAPER.of("d8507a"), 8, fine=1)


@f_("shelf_small", 3)
def shelf_small(k, n):
    """What people keep where they can see it."""
    k.box((.90, .024, .19), (0, -.29, .100), ROOMWOOD, bevel=.004)
    for s in (-1, 1):
        k.tube([(s * .34, -.39, .006), (s * .34, -.36, .010), (s * .34, -.305, .145)], .006, CAST, 6)
        k.box((.020, .11, .005), (s * .34, -.355, .0035), CAST, bevel=.001)
    y = -.278
    for i in range(5):
        b = (n * 5 + i) * 7 % 96
        h, w = k.r.uniform(.17, .22), k.r.uniform(.022, .038)
        x = -.42 + i * .040
        k.box((w, h, .13), (x, y + h / 2, .095), PAPER, bevel=.001)
        k.box((w + .004, h + .006, .134), (x, y + h / 2 + .002, .094), PAINT.of(("7a2a28", "2a3a52", "3a4a38", "8a6a42", "5a3a52")[(i + n) % 5]), bevel=.002)
        k.pane(w, h, (x, y + h / 2 + .002, .1615), "spine_%d" % b)
    if n == 0:
        small_plant(k, .30, y, .10, 1.0)
        k.push((.05, y, .10), (0, 90, 0))
        toy(k, 1)
        k.pop()
        frame_y = y + .075
        k.push((-.10, frame_y, .055), (-12, 6, 0))
        frame(k, .12, .15, 0, 0, "photo", BRASS, .010, .010)
        k.pop()
    elif n == 1:
        small_plant(k, -.10, y, .10, .85, "2a6a8a", 1)
        k.lathe([(0, 0), (.040, 0), (.044, .10), (.040, .115), (.040, .118), (0, .118)], (.10, y, .10), GLASS, sides=16)
        k.lathe([(0, .004), (.038, .004), (.041, .075), (0, .075)], (.10, y, .10), PAPER.of("e0c8a0"), sides=14)
        k.lathe([(0, 0), (.020, 0), (.020, .010), (.006, .016), (.006, .055), (.030, .075), (.034, .120), (.030, .121), (.0, .085)], (.24, y, .09), BRASS, sides=18)
        k.text("2ND", .020, (.24, y + .008, .1112), BLACK, font=HEAVY, depth=0, fine=1, res=1)
        for i in range(3):
            k.ball(.030 - i * .006, (.37, y + (.028, .072, .106)[i], .10), Mat("ceramic", ("d8d2c0", "3a4a52", "b8683a")[i]), 12, squash=(1.1, .85, 1))
    else:
        for i, nm in enumerate(("whiskey_oak", "rum", "tequila")):
            bottle(k, nm, (-.08 + i * .11, y, .10), 0)
        k.push((.33, y, .11), (0, -20, 0))
        toy(k, 0)
        k.pop()


@f_("thermostat", 2)
def thermostat(k, n):
    """A label says not to touch it. It has been touched."""
    if n == 0:
        k.box((.115, .150, .022), (0, 0, .012), PLASTIC.of("e0dcd0"), bevel=.006)
        k.box((.070, .032, .002), (0, .036, .0235), Mat("chrome", "8a9a86"), bevel=.001)
        k.text("64", .024, (0, .036, .0248), BLACK, font=HEAVY, depth=0, fine=1, res=1)
        for s in (-1, 1):
            k.box((.022, .014, .004), (s * .022, -.008, .024), PLASTIC.of("a8a498"), bevel=.001)
    else:
        k.lathe([(0, .022), (.034, .022), (.040, .016), (.052, .014), (.056, 0)], (0, .01, .002), BRASS, (90, 0, 0), sides=26)
        k.lathe([(0, .0235), (.030, .0235)], (0, .01, .002), WHITE, (90, 0, 0), sides=20)
        k.box((.002, .024, .001), (.004, .018, .0262), RED, (0, 0, -22), bevel=0)
    k.box((.100, .024, .0008), (0, -.052 if n == 0 else -.070, .0236 if n == 0 else .003), PAPER.of("e8e0a0"), (0, 0, -4), bevel=0)
    k.text("DO NOT TOUCH", .010, (0, -.052 if n == 0 else -.070, .0243 if n == 0 else .0037), RED, (0, 0, -4), font=HEAVY, depth=0, fine=1, res=1)


@f_("radio_shelf", 2)
def radio_shelf(k, n):
    """KPHL, between two stations of static."""
    k.box((.56, .022, .23), (0, -.10, .118), ROOMWOOD, bevel=.004)
    for s in (-1, 1):
        k.box((.018, .12, .16), (s * .20, -.165, .082), ROOMWOOD, bevel=.003)
    y = -.089
    c = (WOOD.of("6a3c1e"), PAINT.of("8a2a22"))[n]
    k.cut(k.rounded(.36, .21, .045), .13, (-.02, y + .112, .115), c, bevel=.006)
    k.cut(k.rounded(.32, .17, .035), .004, (-.02, y + .112, .182), PAPER.of("c8b48a"), bevel=.001)
    for i in range(9):
        k.box((.150, .004, .003), (-.095, y + .050 + i * .016, .1855), BLACK.shade(1.5), bevel=0, fine=1)
    k.pane(.125, .050, (.070, y + .150, .1855), "radio_dial", shine=.8)
    for i in range(2):
        k.lathe([(.017, 0), (.016, .014), (0, .015)], (.040 + i * .062, y + .080, .184), BRASS, (90, 0, 0), sides=14)
    rod(k, (.13, y + .20, .08), (.19, y + .48, .06), .0025, CHROME, 5)
    k.tube([(-.16, y + .02, .05), (-.24, y, .03), (-.25, -.30, .012)], .003, BLACK, 5)
    k.lathe([(0, 0), (.030, 0), (.034, .080), (.031, .080), (.028, .01), (0, .01)], (.225, y, .13), Mat("ceramic", "d8d2c0"), sides=16)
    for i in range(4):
        rod(k, (.225, y + .02, .13), (.225 + (i - 1.5) * .016, y + .14, .13 + (i % 2) * .015), .003, PAINT.of(("e0b020", "2456a8", "b8281c", "2a7a4a")[i]), 5, fine=1)


@f_("guitar_wall", 2)
def guitar_wall(k, n):
    """Three chords and the truth; for sale, or not."""
    k.box((.07, .10, .014), (0, .30, .008), WOOD.of("4a2c18"), bevel=.003)
    for s in (-1, 1):
        k.tube([(s * .012, .30, .014), (s * .034, .297, .05), (s * .034, .297, .105), (s * .030, .310, .115)], .006, RUBBER, 7)
    k.push((0, -.03, .025), (90, 0, 0))
    k.push((0, 0, 0), (0, 90, 0))
    if n == 0:
        musical(k, 0)
    else:                                                     # electric
        o = [(-.30, .10), (-.24, .165), (-.13, .15), (-.07, .125), (.02, .16), (.10, .145), (.09, .115), (.015, .055), (.015, -.045), (.055, -.095), (.045, -.125), (-.03, -.135), (-.08, -.110), (-.14, -.135), (-.24, -.165), (-.30, -.105)]
        from .tools import flat
        flat(k, o, .042, .020, PAINT.of("1f7a80"), .008)
        flat(k, [(-.20, -.10), (-.12, -.10), (-.02, -.08), (.0, -.02), (.0, .045), (-.03, .075), (-.10, .05), (-.20, .02)], .003, .062, WHITE, .001)
        k.box((.44, .020, .044), (.22, .062, 0), WOOD.of("c89858"), bevel=.004)
        k.box((.43, .005, .042), (.215, .074, 0), WOOD.of("3a2214"), bevel=.001)
        for x in (-.05, -.11, -.17):
            k.box((.020, .012, .066), (x, .068, 0), BLACK, bevel=.003)
        k.box((.030, .014, .070), (-.215, .068, 0), CHROME, bevel=.002)
        k.cut([(.43, -.024), (.60, -.036), (.62, .005), (.60, .040), (.47, .036), (.43, .024)], .014, (0, .060, 0), WOOD.of("c89858"), FLOOR, bevel=.002)
        for i in range(6):
            k.tube([(-.215, .078, -.016 + i * .0064), (.43, .080, -.014 + i * .0056), (.47 + i * .02, .070, .024)], .0006, CHROME, 4, fine=1)
            k.cyl(.0045, .020, (.47 + i * .022, .060, .046), CHROME, (90, 0, 0), sides=8, bevel=0, fine=1)
        for i in range(3):
            k.cyl(.011, .012, (-.14 - i * .035, .070, -.085 - i * .012), BLACK, sides=12, fine=1)
    k.pop()
    k.pop()


@f_("tv_corner", 4)
def tv_corner(k, n):
    """The game, the news, or an ad for the game."""
    k.box((.10, .16, .012), (0, -.02, .007), CAST, bevel=.002)
    k.tube([(0, -.02, .012), (0, -.02, .10), (0, -.02, .15)], .018, CAST, 8)
    k.push((0, 0, .175), (12, 0, 0))
    if n < 3:
        k.box((.92, .54, .050), (0, 0, 0), BLACK, bevel=.006)
        k.box((.60, .34, .040), (0, -.03, -.035), BLACK.shade(1.3), bevel=.010)
        k.pane(.886, .500, (0, .004, .0260), ("tv_game", "tv_news", "tv_ad")[n], shine=1.6)
        k.box((.05, .006, .002), (0, -.258, .0258), CHROME, bevel=0, fine=1)
        k.ball(.003, (.42, -.258, .026), glow("ff3020", 3), 6, fine=1)
    else:                                                     # one that's as deep as it is wide
        k.box((.56, .46, .14), (0, .02, 0), PLASTIC.of("2c2c2e"), bevel=.018)
        k.box((.44, .36, .12), (0, .02, -.08), PLASTIC.of("242426"), bevel=.030)
        k.pane(.44, .33, (0, .045, .0715), "tv_static", shine=1.3)
        k.box((.50, .040, .006), (0, -.168, .071), PLASTIC.of("1a1a1c"), bevel=.001)
        for i in range(5):
            k.box((.022, .010, .004), (.06 + i * .034, -.168, .075), PLASTIC.of("5a5a5c"), bevel=.001, fine=1)
        k.box((.62, .016, .30), (0, -.222, -.02), CAST, bevel=.002)
    k.pop()
    k.tube([(.04, -.02, .12), (.10, -.16, .04), (.06, -.34, .010)], .004, BLACK, 5, fine=1)


# ------------------------------------------------------------------------------------------------------------ on the floor
@f_("papers", 2)
def papers(k, n):
    """An organized person would call it a system."""
    for i in range(9):
        k.push((k.r.uniform(-.19, .19), .0015 + i * .0011, k.r.uniform(-.10, .20)), (0, k.r.uniform(-60, 60), 0))
        k.box((.216, .0008, .279), (0, 0, 0), PAPER.shade(k.r.uniform(.88, 1.05)), bevel=0)
        q = k.r.choice(("mail", "receipt", "form", "notes", "form", "map" if n else "news_1"))
        if q == "form":
            for j in range(9):
                k.box((.15 if j else .09, .0002, .004), (-.012 if j else -.04, .0006, -.10 + j * .024), PAINT.of("6a6c70"), bevel=0, fine=1)
        else:
            k.pane(.19, .25, (0, .0007, 0), q, FLOOR)
        k.pop()
    for i in range(2):
        k.soft((.055, .045, .050), (-.20 + i * .37, .021, .24 - i * .30), PAPER, puff=.4, round_=.7, rough=.006, n=4, wave=6)


@f_("shoes", 3)
def shoes(k, n):
    kinds = ((0, "2a5a9a", 1, "5a3a1c"), (1, "2a2018", 0, "b8b4aa"), (0, "a82a24", 0, "1c1c20"))[n]
    for q in range(2):
        for s in (-1, 1):
            k.push((s * .050 + (q - .5) * .14, .001 if q == 0 or s < 0 else .038, -.06 * q + (.018 if s > 0 else 0)), (0, k.r.uniform(-9, 9), 88 if q == 1 and s > 0 and n != 1 else 0))
            shoe(k, kinds[q * 2], kinds[q * 2 + 1])
            k.pop()


@f_("clothes_heap", 2)
def clothes_heap(k, n):
    """The other closet."""
    cs = (("3a4a6a", "8a2a28", "d8d2c0", "2c2c30", "6a7a4a"), ("5a3a52", "b8a070", "1c2a3a", "a8a8a4", "7a4a2a"))[n]
    for i, c in enumerate(cs):
        w = .34 - i * .035
        lay(k, w, w * .85, .050 + i * .004, FABRIC.of(c), (k.r.uniform(-.06, .06), .010 + i * .020, k.r.uniform(-.05, .05)), k.r.uniform(0, 180), nx=10, nz=9)
    k.tube([(-.16, .012, .10), (-.20, .015, .02), (-.17, .018, -.08), (-.08, .05, -.12)], .010, LEATHER.of("4a2c18"), 5, flat=.25)
    k.box((.034, .026, .006), (-.16, .014, .108), CHROME, (-80, 30, 0), bevel=.001, fine=1)


@f_("pizza_box", 2)
def pizza_box(k, n):
    """Two slices left, which is a kind of present."""
    m = CARD.of("d8c4a0")
    if n == 0:
        k.box((.36, .040, .36), (0, .021, 0), m, (0, 8, 0), bevel=.002)
        k.box((.36, .040, .36), (.015, .063, .010), m.shade(.95), (0, -6, 0), bevel=.002)
        k.pane(.35, .35, (.015, .0838, .010), "pizza_lid", (-90, -6, 0))
        can(k, "soda_cola", (.14, .084, .12), 20)
    else:
        k.box((.36, .003, .36), (0, .003, 0), m, bevel=0)
        for s in (-1, 1):
            k.box((.003, .036, .36), (s * .179, .020, 0), m, bevel=0)
            k.box((.36, .036, .003), (0, .020, s * .179), m.shade(.94), bevel=0)
        k.push((0, .037, -.180), (-108, 0, 0))
        k.box((.36, .003, .36), (0, 0, .18), m, bevel=0)
        k.pane(.35, .35, (0, -.0020, .18), "pizza_lid", (90, 0, 0))
        k.pop()
        for i, a in enumerate((20, 66)):
            o = [(0, 0)] + [(math.cos(math.radians(a + j * 11)) * .155, math.sin(math.radians(a + j * 11)) * .155) for j in range(5)]
            k.cut(o, .010, (0, .011, .02), Mat("crust", "d89a40"), FLOOR, bevel=.002)
            for j in range(4):
                b = math.radians(a + 8 + j * 9)
                k.cyl(.013, .003, (math.cos(b) * (.07 + .05 * (j % 2)), .0175, .02 - math.sin(b) * (.07 + .05 * (j % 2))), PLASTIC.of("a83020"), sides=9, bevel=0, fine=1)
        for i in range(10):
            k.ball(.004, (k.r.uniform(-.14, .14), .006, k.r.uniform(-.14, .14)), Mat("crust", "b87a30"), 5, fine=1)


@f_("bottles_floor", 2)
def bottles_floor(k, n):
    """Last night."""
    names = (("beer_brown", "beer_green", "beer_brown", ""), ("whiskey_rye", "beer_brown", "wine_cheap", ""))[n]
    for i, nm in enumerate(names):
        if i == 3:
            can(k, "beer_light" if n else "beer_lager", (.10, 0, .15), 40)
        elif i == 2:
            k.push((.02, .034, .14), (0, 64, 90))
            bottle(k, nm, (0, -.10, 0), 0, 0)
            k.pop()
        else:
            bottle(k, nm, (-.10 + i * .15, 0, i * .035), k.r.uniform(0, 90), .1)


@f_("toys_floor", 2)
def toys_floor(k, n):
    """Found barefoot."""
    for i, (q, x, z, t) in enumerate((((3, -.10, .06, 20), (2, .10, -.10, 130), (0, .08, .10, -30)), ((1, -.12, -.06, 40), (3, .08, .07, -15), (2, -.02, .15, 200)))[n]):
        k.push((x, .002, z), (0, t, 0))
        toy(k, q)
        k.pop()
    for i in range(7):
        k.push((k.r.uniform(-.20, .18), 0, k.r.uniform(-.21, .16)), (0, k.r.uniform(0, 90), 0))
        c = PLASTIC.of(("d83a2a", "2456a8", "e8b020", "2a8a4a")[i % 4])
        k.box((.032, .010, .016), (0, .005, 0), c, bevel=.0008)
        for u in range(4):
            for w in range(2):
                k.cyl(.0025, .002, (-.012 + u * .008, .011, -.004 + w * .008), c, sides=6, bevel=0, fine=1)
        k.pop()


@f_("pet_bowl", 2)
def pet_bowl(k, n):
    k.box((.46, .004, .25), (0, .002, 0), RUBBER.of("5a5e62"), bevel=.001)
    for s in (-1, 1):
        k.lathe([(0, .008), (.075, .008), (.098, .004), (.100, .010), (.082, .056), (.078, .058), (.070, .020), (0, .018)], (s * .11, .004, 0), CHROME if n == 0 else Mat("ceramic", "2a5a8a" if s > 0 else "c8a040"), sides=24)
    k.lathe([(0, .046), (.0755, .046)], (.11, .004, 0), Mat("chrome", "9ab4b8", glass=True), sides=20)
    for i in range(34):
        a, r = i * 2.4, .066 * math.sqrt(i / 34)
        k.ball(.0075, (-.11 + math.cos(a) * r, .044 - r * .15 + k.r.uniform(0, .006), math.sin(a) * r), PLASTIC.of(("7a4a22", "9a6230")[i % 2]), 5, squash=(1, .6, 1), fine=0 if i < 16 else 1)
    k.text(("BISCUIT", "ADMIRAL")[n], .022, (-.11, .030, .097), WHITE if n else BLACK, (-22, 0, 0), font=HEAVY, depth=0, fine=1, res=1)
    for i in range(4):
        k.ball(.0075, (k.r.uniform(-.24, -.02), .009, k.r.uniform(.08, .16)), PLASTIC.of("7a4a22"), 5, squash=(1, .6, 1), fine=1)


@f_("books_heap", 3)
def books_heap(k, n):
    y = 0
    for i in range(6 - (n == 1)):
        w, d, t = k.r.uniform(.14, .18), k.r.uniform(.20, .24), k.r.uniform(.022, .046)
        b = (n * 31 + i * 11) % 96
        k.push((k.r.uniform(-.018, .018), y, k.r.uniform(-.015, .015)), (0, 90 + k.r.uniform(-22, 22), 0))
        k.box((w - .006, t - .004, d - .008), (.002, t / 2, 0), PAPER.shade(.95), bevel=0)
        c = PAINT.of(("7a2a28", "2a3a52", "3a4a38", "8a6a42", "5a3a52", "1c1c20")[(i + n) % 6])
        for q in (0, 1):
            k.box((w, .0025, d), (0, .00125 if q == 0 else t - .00125, 0), c, bevel=.0005)
        k.box((.003, t, d), (-w / 2, t / 2, 0), c, bevel=.0008)
        k.push((-w / 2 - .0018, t / 2, 0), (0, -90, 0))
        k.pane(t - .002, d - .002, (0, 0, 0), "spine_%d" % b, (0, 0, 90))
        k.pop()
        if i == 5 - (n == 1):
            k.pane(w, d, (0, t + .0005, 0), "book_%d" % b, FLOOR)
        k.pop()
        y += t


@f_("box_open", 3)
def box_open(k, n):
    """Stock that came in on Tuesday."""
    m = CARD.shade((1, .9, 1.08)[n])
    for s in (-1, 1):
        k.box((.44, .24, .005), (0, .125, s * .16), m, bevel=0)
        k.box((.005, .24, .32), (s * .22, .125, 0), m.shade(.93), bevel=0)
        k.box((.44, .005, .155), (0, .240, s * .238), m.shade(1.05), (s * (-14), 0, 0), bevel=0)
        k.push((s * .222, .245, 0), (0, 0, s * (-52)))
        k.box((.150, .004, .315), (s * .075, 0, 0), m.shade(.97), bevel=0)
        k.pop()
    k.box((.43, .005, .31), (0, .008, 0), m.shade(.7), bevel=0)
    k.pane(.26, .13, (0, .13, .1630), ("stamp_box", "stamp_freight", "stamp_fish")[n], tint=(.8, .6, .4))
    k.box((.44, .0008, .045), (0, .006, .1630), PAPER.of("c8a868"), bevel=0, fine=2)
    if n == 0:
        for i in range(12):
            can(k, ("soda_cola", "soda_lime", "soda_orange")[i % 3], (-.165 + (i % 6) * .066, .10, -.055 + (i // 6) * .110), i * 40)
    elif n == 1:
        for i in range(11):
            k.soft((.13, .08, .11), (k.r.uniform(-.13, .13), .19 + k.r.uniform(-.01, .03), k.r.uniform(-.08, .08)), PAPER.of("d8d2c0"), puff=.4, round_=.6, rough=.012, n=3, wave=4, fine=0 if i < 6 else 1)
    else:
        for i in range(5):
            k.box((.060, .19, .24), (-.165 + i * .082, .115, 0), PAPER.of(("d8c04a", "2a5a8a", "b83a2a", "3a7a4a", "e8e0d0")[i]), (0, 0, k.r.uniform(-3, 3)), bevel=.002)
            k.text("KELP & CO", .017, (-.165 + i * .082, .2115, 0), WHITE if i != 4 else BLACK, (-90, 90, 0), font=HEAVY, depth=0, fine=1, res=1)


@f_("cable", 2)
def cable(k, n):
    """It goes somewhere."""
    m = PLASTIC.of(("d86a1c", "2c2c2e")[n])
    p = []
    for i in range(70):                                       # a coil, and the end that got away
        a = i * TAU / 21
        r = .125 + .012 * math.sin(i * 1.7)
        p.append((-.05 + math.cos(a) * r, .007 + .0045 * (i // 21) + .003 * (i % 3), .20 + math.sin(a) * r))
    p += [(.16, .007, .12), (.23, .006, .18), (.30, .006, .10)]
    k.tube(p, .0055, m, 6)
    k.tube([(-.05 - .125, .007, .20), (-.28, .006, .14), (-.36, .006, .24), (-.43, .006, .20)], .0055, m, 6)
    k.box((.036, .026, .032), (.315, .014, .085), m.shade(.8), (0, 30, 0), bevel=.005)
    k.box((.060, .036, .110), (-.44, .019, .185), PLASTIC.of("e8e4d8"), (0, 60, 0), bevel=.006)
    for i in range(3):
        k.box((.004, .001, .012), (-.465 + i * .024, .0375, .172 + i * .014), HOLE, (0, 60, 0), bevel=0, fine=1)


@f_("puddle_sign", 2)
def puddle_sign(k, n):
    """Wet floor. It is always this floor."""
    for s in (-1, 1):
        k.push((0, .60, 0), (s * 14, 0, 0))
        k.cut([(-.14, -.60), (-.09, -.60), (-.075, -.56), (.075, -.56), (.09, -.60), (.14, -.60), (.105, 0), (.075, .025), (-.075, .025), (-.105, 0)], .010, (0, 0, s * -.004), PLASTIC.of("e0b81c"), bevel=.002)
        k.push((0, 0, 0), (0, 180 if s > 0 else 0, 0))
        z = .0102
        k.text("CAUTION", .045, (0, -.09, z + .004), BLACK, font=HEAVY, depth=0, width=.17, res=1)
        k.text("WET FLOOR", .032, (0, -.45, z + .004), BLACK, font=HEAVY, depth=0, width=.20, res=1)
        k.cut([(0, .10), (.09, -.06), (-.09, -.06)], .001, (0, -.27, z + .004), BLACK, bevel=0)
        k.ball(.012, (.005, -.245, z + .006), YELLOW, 7, squash=(1, 1, .15), fine=1)
        k.tube([(.0, -.262, z + .006), (-.020, -.290, z + .006), (.010, -.305, z + .006), (.045, -.300, z + .006)], .006, YELLOW, 5, flat=.3, fine=1)
        k.pop()
        k.pop()
    if n:
        k.lathe([(0, .0015), (.17, .001), (.19, 0)], (.10, 0, .24), Mat("chrome", "7a8a8c", glass=True), sides=20, squash=(1, .6))


@f_("hair", 2)
def hair(k, n):
    """Somebody's old look."""
    cs = (("2a1a10", "4a2c16", "1a1412"), ("8a5a2a", "a8a298", "3a2214"))[n]
    for i in range(48):
        x, z = k.r.gauss(.02, .08), k.r.gauss(.04, .06)
        a, l = k.r.uniform(0, TAU), k.r.uniform(.015, .035)
        k.tube([(x, .002, z), (x + math.cos(a) * l, .006, z + math.sin(a) * l), (x + math.cos(a + .9) * l * 1.6, .002, z + math.sin(a + .9) * l * 1.6)], .0018, FABRIC.of(cs[i % 3]), 4, fine=0 if i % 3 == 0 else 1)
    for i in range(4):
        k.soft((.05, .014, .035), (k.r.uniform(-.08, .12), .006, k.r.uniform(-.04, .12)), FABRIC.of(cs[i % 3]), (0, k.r.uniform(0, 180), 0), puff=.4, round_=.6, rough=.005, n=4, wave=8)


@f_("petals", 1)
def petals(k, n):
    for i in range(30):
        x, z = k.r.gauss(0, .12), k.r.gauss(.03, .06)
        k.lathe([(0, .0016), (.010, .003), (.013, .0015)], (x, 0, z), PAPER.of(("d85a7a", "e8e0d0", "e0b020", "b02838")[i % 4]), (0, k.r.uniform(0, 90), 0), sides=7, squash=(1, .6), fine=0 if i % 2 == 0 else 1)
    for i in range(6):
        x, z, a = k.r.uniform(-.2, .2), k.r.uniform(-.05, .12), k.r.uniform(0, TAU)
        k.tube([(x, .003, z), (x + math.cos(a) * .05, .004, z + math.sin(a) * .05), (x + math.cos(a) * .11, .003, z + math.sin(a) * .12)], .002, PAINT.of("3f7a34"), 4)
        k.tube([(x, .003, z), (x + math.cos(a + 1) * .025, .008, z + math.sin(a + 1) * .025), (x + math.cos(a + 1) * .055, .003, z + math.sin(a + 1) * .055)], [.001, .011, .001], PAINT.of("2f6a2c"), 5, flat=.2)


# ---------------------------------------------------------------------------------------------------------- by the till
@f_("candy", 3)
def candy(k, n):
    """Impulse."""
    cs = (("b8281c", "e0b020", "2456a8"), ("7a3a9a", "2a8a4a", "d8681c"), ("1c1c20", "d85a7a", "e8e0d0"))[n]
    names = (("KELPO", "NUTTER", "BLUE JAY"), ("PLUMP", "LIMERS", "HOTCHA"), ("BITTER", "ROSIE", "MILKS"))[n]
    for i in range(3):
        y, z = i * .066, .040 - i * .052
        k.box((.37, .012, .062), (0, y + .006, z), CARD.of("d8d0c0"), bevel=.001)
        k.box((.37, .040, .003), (0, y + .020, z + .031), PAINT.of(cs[i]), bevel=0)
        k.text(names[i], .024, (0, y + .020, z + .0332), WHITE if cs[i] != "e8e0d0" else BLACK, font=HEAVY, depth=0, res=1)
        for s in (-1, 1):
            k.box((.003, .050, .062), (s * .185, y + .025, z), CARD.of("d8d0c0"), bevel=0)
        for q in range(9 - k.r.randint(0, 2)):
            k.push((-.158 + q * .0395, y + .040, z - .004), (-28, 0, k.r.uniform(-3, 3)))
            k.box((.034, .062, .012), (0, 0, 0), PAINT.of(cs[i]).shade(k.r.uniform(.85, 1.15)), bevel=.003)
            k.box((.036, .005, .002), (0, .033, 0), CHROME, bevel=0, fine=1)
            k.box((.026, .024, .0005), (0, .004, .0064), WHITE, bevel=0, fine=1)
            k.pop()


@f_("tips", 3)
def tips(k, n):
    """Tipping: like the lottery, but it works."""
    k.lathe([(0, 0), (.048, 0), (.054, .010), (.054, .125), (.042, .142), (.044, .158), (.041, .158), (.038, .142), (.050, .122), (.050, .012), (0, .010)], (0, 0, 0), GLASS, sides=22)
    for i in range(6):
        k.push((k.r.uniform(-.012, .012), .025 + i * .014, k.r.uniform(-.012, .012)), (k.r.uniform(-50, 50), i * 63, k.r.uniform(-40, 40)))
        k.pane(.070, .030, (0, 0, 0), ("bill_1", "bill_1", "bill_20")[i % 3], both=True)
        k.pop()
    for i in range(12):
        k.cyl(.0105, .0016, (k.r.uniform(-.030, .030), .013 + (i // 5) * .002, k.r.uniform(-.030, .030)), BRASS if i % 3 == 0 else CHROME, (k.r.uniform(-9, 9), 0, 0), sides=12, bevel=0, fine=1)
    k.pane(.066, .030, (.006, .155, 0), "bill_1", (0, 20, 62), both=True)
    k.box((.075, .050, .0008), (0, .070, .0555), PAPER.of(("e8e0a0", "e8e4d8", "c8d8e0")[n]), (0, 0, -4), bevel=0)
    for i, t in enumerate((("TIPS", "for college"), ("TIPS", "= karma"), ("fear", "of change?"))[n]):
        k.text(t, .020 - i * .007, (0, .080 - i * .022, .0563), BLACK, (0, 0, -4), font=HAND, depth=0, fine=i, res=1)


@f_("bell", 1)
def bell(k, n):
    k.lathe([(0, 0), (.044, 0), (.047, .004), (.044, .012), (0, .013)], (0, 0, 0), BLACK, sides=22)
    k.lathe([(.045, .016), (.043, .032), (.034, .047), (.018, .056), (0, .058)], (0, 0, 0), CHROME, sides=26)
    k.cyl(.0035, .012, (0, .064, 0), CHROME, sides=8, bevel=0)
    k.ball(.0075, (0, .071, 0), CHROME, 10, squash=(1, .7, 1))


@f_("scratchers", 2)
def scratchers(k, n):
    """Retirement plans."""
    k.box((.35, .36, .010), (0, .18, -.075), PLASTIC.of("e8e4d8"), bevel=.002)
    for s in (-1, 1):
        k.box((.008, .33, .055), (s * .171, .165, -.045), GLASS, bevel=0)
    names = ("LUCKY CRAB", "$$$ FOG", "7-11-19", "WIN A BOAT", "KING TIDE", "GOLD RUSH", "BIG FISH", "RAIN CHECK", "LAST DOLLAR", "FERRY RICH", "JACKPOT JAY", "OYSTER")
    cs = ("c8281c", "2a6a8a", "e0a81c", "2a7a4a", "6a3a8a", "d8681c", "1c3a6a", "5a8a9a", "8a1c3a", "b8881c", "3a5ac0", "a87a9a")
    for i in range(12):
        x, y = -.129 + (i % 4) * .086, .055 + (i // 4) * .108
        q = (i * 5 + n * 3) % 12
        for j in range(3):
            k.box((.078, .090, .0012), (x, y - j * .003, -.062 + j * .003), PAINT.of(cs[q]), (-6, 0, 0), bevel=0, fine=0 if j == 2 else 2)
        k.text(names[q], .0125, (x, y + .024, -.0525), WHITE, (-6, 0, 0), font=HEAVY, depth=0, fine=1, res=1, width=.070)
        k.box((.058, .030, .0004), (x, y - .018, -.0560), STEEL, (-6, 0, 0), bevel=0)
        k.box((.078, .014, .002), (x, y - .050, -.044), CHROME, bevel=0, fine=1)
    k.box((.35, .030, .004), (0, .372, -.072), RED, bevel=.001)
    k.text("PLAY!  (YOU WON'T)", .018, (0, .372, -.0695), YELLOW, font=HEAVY, depth=0, fine=1, res=1)


@f_("plant_pot", 3)
def plant_pot(k, n):
    small_plant(k, 0, 0, 0, 1.25, ("b8683a", "d8d2c0", "2a4a4a")[n], 1 if n == 1 else 0)
    k.lathe([(0, .002), (.064, .002), (.072, .012), (.069, .013), (.060, .005), (0, .005)], (0, 0, 0), Mat("ceramic", ("b8683a", "d8d2c0", "2a4a4a")[n]), sides=18)


@f_("papers_top", 2)
def papers_top(k, n):
    """In, out, and the third one."""
    for i in range(3):
        y = i * .068
        k.box((.25, .004, .33), (0, y + .004, 0), PLASTIC.of(("2c2c2e", "8a8e90")[n]), bevel=.001)
        for s in (-1, 1):
            k.box((.004, .042, .33), (s * .125, y + .024, 0), PLASTIC.of(("2c2c2e", "8a8e90")[n]), bevel=.001)
            if i < 2:
                rod(k, (s * .125, y + .04, -.13), (s * .125, y + .075, -.13), .004, CHROME, 6)
                rod(k, (s * .125, y + .04, .13), (s * .125, y + .075, .13), .004, CHROME, 6)
        for j in range((4, 9, 2)[i]):
            k.box((.212, .0022, .276), (k.r.uniform(-.006, .006), y + .0075 + j * .0024, k.r.uniform(.0, .02)), PAPER.shade(k.r.uniform(.88, 1.05)), (0, k.r.uniform(-3, 3), 0), bevel=0, fine=0 if j % 3 == 0 else 1)
        k.text(("LATER", "OUT", "IN")[i], .016, (0, y + .014, .1662), WHITE, font=HEAVY, depth=0, fine=1, res=1) if i else k.text("LATER", .016, (0, .014, .1662), WHITE, font=HEAVY, depth=0, fine=1, res=1)
    k.lathe([(0, .152), (.030, .152), (.034, .160), (.026, .20), (.030, .235)], (0, 0, -.06), PAINT.of("8a2a22"), sides=14, fine=1)


@f_("mug", 5)
def mug(k, n):
    c = ("d8d2c0", "1c3a6a", "b8281c", "2a2a2c", "7aa08a")[n]
    m = Mat("ceramic", c)
    k.lathe([(0, 0), (.034, 0), (.040, .006), (.040, .092), (.0385, .095), (.036, .092), (.036, .010), (0, .010)], (0, 0, 0), m, sides=24)
    k.tube([(.039, .076, 0), (.058, .078, 0), (.070, .062, 0), (.068, .036, 0), (.054, .022, 0), (.038, .022, 0)], .0062, m, 8, flat=1.0)
    k.cyl(.0355, .001, (0, .074, 0), Mat("chrome", "2a160a"), sides=20, bevel=0)
    t = ("#1 BOSS*", "HERONS", "NO.", "KPHL", "ferry rat")[n]
    k.text(t, .019 if n != 2 else .034, (0, .050, .0408), BLACK if n in (0, 4) else WHITE, font=HAND if n == 4 else HEAVY, depth=0, res=1, width=.050 if n != 2 else None)


@f_("charity", 2)
def charity(k, n):
    """For the lifeboats, or for the gulls."""
    if n == 0:
        m = PAINT.of("c8481c")
        k.cut([(-.055, .040), (-.045, .012), (-.020, 0), (.030, 0), (.055, .020), (.062, .048), (-.055, .048)], .050, (0, .012, 0), m, bevel=.005)
        k.box((.044, .034, .036), (-.004, .078, 0), WHITE, bevel=.004)
        k.box((.028, .003, .005), (-.004, .0965, 0), HOLE, bevel=0)
        rod(k, (-.004, .095, -.012), (-.004, .165, -.012), .002, CHROME, 5)
        k.cut([(0, 0), (.036, -.011), (0, -.022)], .001, (-.003, .164, -.012), RED, bevel=0)
        k.box((.130, .012, .064), (0, .006, 0), PAINT.of("1c3a6a"), bevel=.003)
        k.text("HARBOR RESCUE", .009, (0, .0065, .0325), WHITE, font=HEAVY, depth=0, fine=1, res=1)
    else:
        k.lathe([(0, 0), (.046, 0), (.050, .008), (.050, .120), (.052, .124), (.050, .134), (0, .135)], (0, 0, 0), PLASTIC.of("e8e4d8"), sides=22)
        k.box((.030, .002, .005), (0, .1358, 0), HOLE, bevel=0)
        k.lathe([(.0506, .030), (.0506, .100)], (0, 0, 0), PAINT.of("2a6a8a"), sides=22)
        k.text("GULLS", .020, (0, .078, .0512), WHITE, font=HEAVY, depth=0, fine=1, res=1, width=.055)
        k.text("they need us", .009, (0, .056, .0512), WHITE, font=HAND, depth=0, fine=1, res=1)


# -------------------------------------------------------------------------------------------------------- from the ceiling
@f_("duct", 2)
def duct(k, n):
    """Air, in theory."""
    m = ZINC
    k.cyl(.20, 3.2, (0, -.24, 0), m, (90, 0, 0), sides=22, bevel=0) if n == 0 else k.box((.46, .32, 3.2), (0, -.22, 0), m, bevel=.004)
    for i in range(5):
        z = -1.6 + i * .8
        if n == 0:
            k.lathe([(.200, -.022), (.208, -.020), (.208, .020), (.200, .022)], (0, -.24, z * .985), m.shade(.88), (90, 0, 0), sides=22)
        else:
            k.box((.475, .335, .030), (0, -.22, z * .985), m.shade(.88), bevel=.003)
        if i in (1, 3):
            for s in (-1, 1):
                rod(k, (s * .20, 0, z), (s * .20, -.24, z), .004, STEEL, 5)
    for z in (-.8, .8):
        k.box((.30, .020, .16), (0, -.445 if n == 0 else -.386, z), m.shade(.8), bevel=.003)
        for i in range(5):
            k.box((.27, .003, .014), (0, -.456 if n == 0 else -.397, z - .055 + i * .027), HOLE, (30, 0, 0), bevel=0, fine=1)
    for i in range(3):                                        # what the draft does with ribbon
        k.tube([(-.06 + i * .06, -.455 if n == 0 else -.395, .87), (-.06 + i * .06, -.50, .92 + i * .01), (-.055 + i * .06, -.52, 1.00)], .004, FABRIC.of("d83a2a"), 4, flat=.15, fine=1)


@f_("hanging_sign", 5)
def hanging_sign(k, n):
    t, c = (("SPECIALS", "b8281c"), ("AISLE 2", "24483e"), ("PAY HERE", "1c3a6a"), ("NEW IN", "8a5a1c"), ("HELP?", "5a3a6a"))[n]
    for s in (-1, 1):
        k.tube([(s * .46, 0, 0), (s * .46, -.30, 0)], .0018, STEEL, 4)
        k.lathe([(.014, 0), (.010, -.010), (0, -.012)], (s * .46, 0, 0), WHITE, sides=9, fine=1)
        k.tube([(s * .46, -.30, 0), (s * .465, -.312, 0), (s * .46, -.322, 0)], .003, CHROME, 5, fine=1)
    k.box((1.10, .25, .012), (0, -.435, 0), PAINT.of(c), bevel=.002)
    for s in (0, 180):
        k.push((0, -.435, 0), (0, s, 0))
        k.box((1.07, .22, .001), (0, 0, .0066), WHITE, bevel=0, fine=2)
        k.box((1.055, .205, .001), (0, 0, .0076), PAINT.of(c), bevel=0, fine=2)
        k.text(t, .125, (0, 0, .0086), WHITE, font=HEAVY, depth=0, width=.92, res=2)
        k.pop()


@f_("vent", 2)
def vent(k, n):
    m = PAINT.of("d8d6cc")
    if n == 0:
        k.box((.50, .010, .50), (0, -.006, 0), m, bevel=.002)
        for q in range(4):
            r = .22 - q * .05
            for a in range(4):
                k.push((0, -.014, 0), (0, a * 90, 0))
                k.box((r * 2, .003, .030), (0, 0, r), m.shade(.95), (35, 0, 0), bevel=0, fine=0 if q < 2 else 1)
                k.pop()
        k.box((.44, .001, .44), (0, -.0115, 0), HOLE, bevel=0)
    else:
        k.box((.50, .012, .30), (0, -.007, 0), m, bevel=.002)
        k.box((.45, .001, .25), (0, -.0134, 0), HOLE, bevel=0)
        for i in range(11):
            k.box((.45, .002, .020), (0, -.017, -.115 + i * .023), m.shade(.93), (38, 0, 0), bevel=0, fine=0 if i % 2 == 0 else 1)
        k.box((.05, .002, .08), (.06, -.024, .02), FABRIC.of("6a665e"), (20, 30, 0), bevel=0, fine=1)


@f_("sprinkler", 1)
def sprinkler(k, n):
    """The red pipe everyone is told not to hang things from."""
    k.cyl(.020, 3.0, (0, -.075, 0), RED, (90, 0, 0), sides=12, bevel=0)
    for z in (-1.1, 0, 1.1):
        k.cyl(.027, .07, (0, -.075, z), RED.shade(.85), (90, 0, 0), sides=12, bevel=.003)
        k.cyl(.012, .05, (0, -.105, z), BRASS, sides=10)
        for s in (-1, 1):
            k.tube([(s * .008, -.125, z), (s * .017, -.140, z), (s * .004, -.156, z)], .0025, BRASS, 5, fine=1)
        k.cyl(.003, .026, (0, -.142, z), Mat("chrome", "c8281c"), sides=6, bevel=0, fine=1)
        k.lathe([(.022, -.160), (.020, -.157), (0, -.156)], (0, 0, z), BRASS, sides=12)
    for z in (-.6, .6):
        rod(k, (0, 0, z), (0, -.055, z), .004, STEEL, 5)
        k.tube([(-.022, -.075, z), (-.016, -.055, z), (0, -.050, z), (.016, -.055, z), (.022, -.075, z), (0, -.098, z)], .003, STEEL, 5, close=True, fine=1)
