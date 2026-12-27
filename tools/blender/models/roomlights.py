"""What lights a room (data/interiors/lights.json says which place has which). Origin at the ceiling, the long side along x. What shines
is part of the model: the game takes the alpha of all of it down when somebody switches it off."""
import math

from kit import CHROME, CLOTH, FABRIC, PAINT, PLASTIC, STEEL, ZINC, Mat, glow
from . import model
from .rough import WHITE
from .tools import BRASS, TAU, rod

BLACK = PAINT.of("15161a")
IRON = PAINT.of("2b2d30")
COOL, SOFT, WARM = "f2f6ff", "fff0d8", "ffd8a0"


def tube(k, x0, x1, y, z, power, r=.013, color=COOL):
    rod(k, (x0, y, z), (x1, y, z), r, glow(color, power), 8)


def canopy(k, r=.06, mat=BLACK):
    k.lathe([(0, 0), (r, 0), (r * .94, -.016), (r * .3, -.028), (0, -.028)], (0, 0, 0), mat, sides=18)


@model("furniture", "room_light", 17)
def room_light(k, n):
    """Lens panel, louver panel, shop tubes, wraparound, globe, drum, bell, track, bar, bulbs, dome, cage; over a table, their
    top at 0 where the cord ends: a small cone, three shades on a rail; on a
    wall, their middle at 0, away from it is +z: brass with a linen shade, a globe on an arm, light up and down."""
    if n < 2:                          # lies in the grid of the ceiling
        w, d = 1.19, .59
        for s in (-1, 1):
            k.box((w, .018, .028), (0, -.007, s * (d / 2 - .014)), WHITE, bevel=.002)
            k.box((.028, .018, d - .056), (s * (w / 2 - .014), -.007, 0), WHITE, bevel=.002)
        if n == 0:                     # an acrylic lens, brighter where the tubes are
            for i in range(6):
                z = -d / 2 + .028 + (d - .056) * (i + .5) / 6
                k.box((w - .056, .006, (d - .056) / 6), (0, -.004, z), glow(COOL, 2.6 if i in (1, 4) else 2.1), bevel=0)
            k.box((.05, .003, .004), (.31, -.0085, .1), PAINT.of("3a3324"), (0, 40, 0), bevel=0, fine=1)
        else:                          # a deep one: tubes behind blades of bare aluminum
            k.box((w - .056, .004, d - .056), (0, -.001, 0), glow("dfe6f0", .9), bevel=0)
            for s in (-1, 0, 1):
                tube(k, -.55, .55, -.006, s * .17, 3.4)
            for i in range(1, 6):
                k.box((.006, .018, d - .056), (-w / 2 + .028 + (w - .056) * i / 6, -.012, 0), CHROME, bevel=0, fine=0 if i % 2 else 1)
            for s in (-1, 1):
                k.box((w - .056, .018, .006), (0, -.012, s * .085), CHROME, bevel=0)
    elif n == 2:                       # two bare tubes under a bent sheet, on chains
        y = -.34
        for s in (-1, 1):
            k.add([(-.62, y + .035, s * .03), (.62, y + .035, s * .03), (.62, y - .015, s * .15), (-.62, y - .015, s * .15),
                   (-.62, y + .039, s * .03), (.62, y + .039, s * .03), (.62, y - .011, s * .152), (-.62, y - .011, s * .152)],
                  [(0, 1, 2, 3), (7, 6, 5, 4)] if s < 0 else [(3, 2, 1, 0), (4, 5, 6, 7)], WHITE)
            tube(k, -.585, .585, y - .008, s * .055, 3.6 if s > 0 else 3.2)
            for x in (-.60, .60):
                k.box((.018, .045, .032), (x, y - .002, s * .055), WHITE, bevel=.002, fine=1)
            rod(k, (s * .48, 0, 0), (s * .48, y + .09, 0), .0035, ZINC, 5)
            k.cyl(.016, .012, (s * .48, -.006, 0), ZINC, sides=10, fine=1)
        k.box((1.24, .055, .062), (0, y + .062, 0), WHITE, bevel=.006)
        k.tube([(.60, y + .07, 0), (.63, y + .16, .01), (.61, -.10, .0), (.60, 0, 0)], .004, BLACK, 5, fine=1)
    elif n == 3:                       # a lens bent round the tubes
        k.box((1.22, .022, .20), (0, -.011, 0), WHITE, bevel=.003)
        arch = [(z, -.022 - .052 * math.sqrt(max(1 - (z / .118) ** 2, 0))) for z in (-.118, -.105, -.07, 0, .07, .105, .118)]
        v = [(x, y, z) for x in (-.595, .595) for z, y in arch]
        m = len(arch)
        k.add(v, [(i, i + 1, m + i + 1, m + i) for i in range(m - 1)], glow(COOL, 2.4), angle=60, outward=True)
        for s in (-1, 1):
            k.box((.022, .064, .248), (s * .605, -.040, 0), WHITE, bevel=.012)
    elif n == 4:                       # a school's globe on a stem
        canopy(k, .065, BRASS)
        rod(k, (0, -.02, 0), (0, -.36, 0), .007, BRASS, 8)
        k.lathe([(0, -.35), (.035, -.352), (.07, -.375), (.072, -.40)], (0, 0, 0), BRASS, sides=22)
        k.lathe([(0, -.655), (.07, -.645), (.13, -.605), (.158, -.54), (.15, -.475), (.105, -.42), (.066, -.398)], (0, 0, 0), glow(SOFT, 2.2), sides=26)
        for y in (-.525, -.545):
            k.lathe([(.1585, y - .003), (.160, y), (.1585, y + .003)], (0, 0, 0), BRASS, sides=26, fine=1)
    elif n == 5:                       # linen round a frame
        canopy(k, .075, BRASS)
        rod(k, (0, -.02, 0), (0, -.10, 0), .006, BRASS, 8)
        k.lathe([(.21, -.245), (.215, -.09)], (0, 0, 0), Mat("fabric", "f0dcb8", glow=1.1), sides=32)
        k.lathe([(.207, -.09), (.202, -.245)], (0, 0, 0), Mat("fabric", "fff0d8", glow=1.6), sides=32, fine=1)
        k.cyl(.200, .004, (0, -.236, 0), glow(SOFT, 1.9), sides=30)
        for y in (-.09, -.245):
            k.lathe([(.217, y - .005), (.219, y), (.217, y + .005)], (0, 0, 0), BRASS, sides=32, fine=1)
        k.ball(.010, (0, -.246, 0), BRASS, 10, fine=1)
    elif n == 6:                       # out of a factory
        canopy(k, .055)
        rod(k, (0, -.02, 0), (0, -.44, 0), .008, IRON, 8)
        k.cyl(.040, .10, (0, -.46, 0), IRON, sides=16)
        enamel = PAINT.of(("1f3a34", "3a1a18", "20262c")[0])
        k.lathe([(.225, -.70), (.218, -.66), (.17, -.58), (.09, -.525), (.043, -.505), (.04, -.49)], (0, 0, 0), enamel, sides=30)
        k.lathe([(.041, -.51), (.088, -.533), (.166, -.588), (.213, -.664), (.222, -.70)], (0, 0, 0), Mat("paint", "f4f1e8", glow=.55), sides=30)
        k.lathe([(0, -.695), (.032, -.685), (.046, -.655), (.034, -.61), (.018, -.575), (.018, -.52)], (0, 0, 0), glow(WARM, 4.2), sides=16)
    elif n == 7:                       # four spots on a rail, each looks somewhere else
        k.box((1.70, .026, .034), (0, -.013, 0), BLACK, bevel=.003)
        k.box((.13, .032, .040), (-.785, -.017, 0), BLACK, bevel=.004)
        for i in range(4):
            x = -.62 + i * .42
            s = 1 if i % 2 else -1
            k.box((.07, .022, .032), (x, -.036, 0), BLACK, bevel=.003, fine=1)
            rod(k, (x, -.045, 0), (x, -.095, 0), .006, BLACK, 6)
            k.push((x, -.115, 0), (s * 42, (i - 1.5) * 16, 0))
            k.lathe([(0, .055), (.026, .05), (.036, .03), (.040, -.075), (.036, -.078)], (0, 0, 0), BLACK, sides=18)
            k.cyl(.034, .004, (0, -.068, 0), glow(SOFT, 5.0), sides=16)
            k.pop()
    elif n == 8:                       # a bar on two wires
        y = -.55
        for s in (-1, 1):
            rod(k, (s * .60, 0, 0), (s * .60, y + .03, 0), .0018, STEEL, 4)
            k.cyl(.022, .018, (s * .60, -.009, 0), BLACK, sides=14, fine=1)
        k.tube([(-.60, -.01, .004), (-.605, y * .5, .008), (-.60, y + .03, .004)], .0028, BLACK, 5, fine=1)
        k.box((1.50, .062, .044), (0, y, 0), BLACK, bevel=.004)
        k.box((1.47, .006, .032), (0, y - .031, 0), glow(SOFT, 3.6), bevel=0)
    elif n == 9:                       # bare bulbs on cords of different length
        canopy(k, .13)
        for i in range(5):
            a = TAU * i / 5 + .4
            x, z, y = math.cos(a) * (.10 + .05 * (i % 2)), math.sin(a) * (.10 + .05 * (i % 3) * .6), -.42 - .11 * ((i * 2) % 5) / 2
            k.tube([(math.cos(a) * .05, -.02, math.sin(a) * .05), (x * .8, y * .4, z * .8), (x, y, z)], .0032, BLACK, 5)
            k.cyl(.017, .055, (x, y - .025, z), BRASS, sides=12)
            k.lathe([(0, -.13), (.020, -.124), (.033, -.095), (.028, -.055), (.014, -.02), (.013, 0)], (x, y - .05, z), glow("ffdcae", 3.2), sides=14)
    elif n == 10:                      # what every rental has
        k.lathe([(.165, 0), (.172, -.02), (.160, -.034)], (0, 0, 0), BRASS, sides=30)
        k.lathe([(0, -.108), (.075, -.098), (.125, -.070), (.156, -.030)], (0, 0, 0), glow(SOFT, 2.3), sides=28)
        k.lathe([(0, -.128), (.008, -.122), (.011, -.110), (.004, -.104)], (0, 0, 0), BRASS, sides=10, fine=1)
        for i in range(3):
            k.box((.012, .003, .007), (k.r.uniform(-.06, .06), -.1035, k.r.uniform(-.05, .05)), BLACK, bevel=0, fine=1)
    elif n == 12:
        k.lathe([(0, 0), (.018, -.002), (.022, -.03), (.03, -.045)], (0, 0, 0), BRASS, sides=16)
        k.lathe([(.165, -.17), (.150, -.135), (.075, -.07), (.028, -.045), (0, -.045)], (0, 0, 0), PAINT.of("16382e"), sides=28)
        k.lathe([(.027, -.05), (.073, -.077), (.147, -.140), (.163, -.17)], (0, 0, 0), Mat("paint", "f4f1e8", glow=.7), sides=28)
        k.lathe([(0, -.165), (.022, -.158), (.030, -.13), (.018, -.08), (.016, -.05)], (0, 0, 0), glow(WARM, 4.0), sides=14)
    elif n == 13:
        rod(k, (-.72, -.02, 0), (.72, -.02, 0), .011, BRASS, 10)
        for s in (-1, 1):
            k.ball(.020, (s * .73, -.02, 0), BRASS, 12)
        for x in (-.48, 0, .48):
            k.cyl(.024, .05, (x, -.045, 0), BRASS, sides=14)
            k.lathe([(.175, -.20), (.165, -.165), (.09, -.09), (.030, -.066), (0, -.066)], (x, 0, 0), PAINT.of("12402c"), sides=28)
            k.lathe([(.029, -.071), (.088, -.097), (.162, -.170), (.173, -.20)], (x, 0, 0), Mat("paint", "f4f1e8", glow=.7), sides=28)
            k.lathe([(.174, -.205), (.178, -.20), (.174, -.195)], (x, 0, 0), BRASS, sides=28, fine=1)
            k.lathe([(0, -.19), (.022, -.182), (.032, -.155), (.018, -.10), (.016, -.07)], (x, 0, 0), glow(WARM, 4.0), sides=14)
    elif n == 14:
        k.lathe([(0, .014), (.036, .012), (.045, 0)], (0, -.05, 0), BRASS, (90, 0, 0), sides=20)
        k.tube([(0, -.05, .01), (0, -.075, .07), (0, -.05, .11), (0, .0, .11)], .006, BRASS, 8)
        k.lathe([(.082, -.01), (.058, .13)], (0, .02, .11), Mat("fabric", "f0dcb8", glow=1.5), sides=22)
        k.lathe([(.056, .13), (.080, -.01)], (0, .02, .11), Mat("fabric", "fff0d8", glow=2.2), sides=22, fine=1)
        k.ball(.022, (0, .07, .11), glow(WARM, 4.0), 12, fine=1)
    elif n == 15:
        k.lathe([(0, .016), (.045, .014), (.055, 0)], (0, -.04, 0), IRON, (90, 0, 0), sides=20)
        k.tube([(0, -.04, .01), (0, -.06, .06), (0, -.03, .11)], .008, IRON, 8)
        k.cyl(.038, .025, (0, -.022, .115), IRON, sides=18)
        k.ball(.078, (0, .062, .115), glow(SOFT, 2.2), 20)
    elif n == 16:
        k.box((.10, .26, .075), (0, 0, .0375), IRON, bevel=.004)
        for s in (-1, 1):
            k.box((.080, .004, .055), (0, s * .131, .0375), glow(WARM, 4.5), bevel=0)
    else:                              # a jar in a cage, on conduit
        k.box((.11, .045, .11), (0, -.022, 0), ZINC, bevel=.006)
        rod(k, (-.9, -.018, 0), (.9, -.018, 0), .010, ZINC, 8)
        k.cyl(.052, .03, (0, -.058, 0), ZINC, sides=18)
        k.lathe([(0, -.215), (.028, -.208), (.042, -.18), (.045, -.075)], (0, 0, 0), glow(SOFT, 2.8), sides=18)
        for i in range(6):
            a = TAU * i / 6
            c, s = math.cos(a), math.sin(a)
            k.tube([(c * .056, -.07, s * .056), (c * .058, -.17, s * .058), (c * .034, -.225, s * .034), (0, -.238, 0)], .0028, ZINC, 5)
        for y in (-.115, -.165):
            k.tube([(math.cos(TAU * j / 14) * .058, y, math.sin(TAU * j / 14) * .058) for j in range(14)], .0024, ZINC, 5, close=True, fine=1)
