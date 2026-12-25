"""Lowtide Auto under the viaduct (src/bake/chop_shop.gd), what stands under the roof of a gas station (src/bake/service.gd), and what
the hideout has on its walls."""
import math

from kit import CARD, CAST, CHROME, FABRIC, LEATHER, PAINT, PAPER, PLASTIC, RUBBER, STEEL, Mat, glow
from . import model
from .goods import book_row
from .rough import RUST, WHITE, lay
from .shops import BLACK, car_lift, engine_hoist, f_, motor
from .tools import HEAVY, TAU, rod
from .yard import CONCRETE, SANS, prop

DARK = PAINT.of("1e2123")
YELLOW = PAINT.of("d8a01c")
PRIMER = PAINT.of("7a4238")
BARE = PAINT.of("8c8a84")


# --------------------------------------------------------------------------------------------------------------- the gas station
@prop("pump_island", 2)
def pump_island(k, n):
    """Its curb, a hoop at each end, the pump with a hose either side, a bin, the bucket for the windshield. The crown over it, in the
    brand's color and with the number, is part of the map."""
    r = k.r
    k.box((1.0, .17, 2.9), (0, .085, 0), CONCRETE, bevel=.022)
    for s in (-1, 1):
        k.box((.012, .13, 2.84), (s * .497, .09, 0), YELLOW.shade(.95), bevel=0, fine=2)
        for i in range(6):
            k.box((.0135, .10, .16), (s * .498, .09, -1.2 + i * .48), DARK, (24, 0, 0), bevel=0, fine=1)
    for j in (-1, 1):                                 # hoops
        z = j * 1.3
        k.tube([(-.36, .17, z), (-.36, .90, z), (-.33, .98, z), (-.27, 1.01, z), (.27, 1.01, z), (.33, .98, z), (.36, .90, z), (.36, .17, z)], .045, YELLOW, 14)
        for e in (-1, 1):
            k.cyl(.085, .014, (e * .36, .177, z), STEEL, sides=16, bevel=.003, fine=2)
            for q in range(4):
                a = math.radians(45 + q * 90)
                k.bolt((e * .36 + math.cos(a) * .066, .184, z + math.sin(a) * .066), .008, CHROME)
            k.tube([(e * .36, .42, z), (e * .36, .56, z)], .0465, DARK, 14, fine=1)
        k.box((.22, .05, .004), (.02 * j, 1.01, z + j * .046), PAINT.of("8a6a2a"), (0, 0, r.uniform(-4, 4)), bevel=0, fine=1)          # where a bumper was
    # The pump.
    k.box((.52, .07, .96), (0, .205, 0), DARK, bevel=.006)
    k.box((.44, .98, .90), (0, .73, 0), PAINT.of(("d8d8d2", "c8ccce")[n]), bevel=.014)
    k.box((.50, .60, .96), (0, 1.51, 0), PAINT.of(("2a2e30", "343a3e")[n]), bevel=.016)
    for e in (-1, 1):
        k.box((.004, .84, .39), (e * .2215, .72, .225), PAINT.of("bfc2c0"), bevel=.002, fine=2)
        k.box((.004, .84, .39), (e * .2215, .72, -.225), PAINT.of("bfc2c0"), bevel=.002, fine=2)
        for q in (-1, 1):
            k.cyl(.012, .006, (e * .225, .40, q * .06), CHROME, (0, 0, 90), sides=10, bevel=.001, fine=1)
        for q in range(6):
            k.box((.003, .010, .22), (e * .2245, .33 + q * .026, .225), DARK, bevel=0, fine=1)
        k.push((e * .250, 0, 0), (0, 90 * e, 0))      # from here x is along the pump, z out of it
        k.box((.70, .38, .012), (0, 1.52, .004), BLACK, bevel=.004)
        for q, t in enumerate(("THIS SALE", "GALLONS")):      # the numbers: src/view/car_life_view.gd
            k.box((.38, .095, .004), (-.13, 1.635 - q * .125, .011), glow("b8c8a8", .55), bevel=0)
            k.text(t, .016, (-.25, 1.670 - q * .125, .0135), DARK, font=SANS, depth=0, fine=1)
        k.box((.20, .125, .004), (.215, 1.615, .011), glow(("4aa0d8", "e0a040")[n], .7), bevel=0)
        k.text(("HOT COFFEE", "WET? WASH IT")[n], .021, (.215, 1.635, .0135), WHITE, font=HEAVY, depth=0, fine=1)
        k.text(("INSIDE", "ASK INSIDE")[n], .016, (.215, 1.590, .0135), WHITE, font=SANS, depth=0, fine=1)
        for i in range(12):                           # keys
            k.box((.026, .017, .008), (.170 + i % 3 * .036, 1.520 - i // 3 * .025, .012), CHROME if i not in (9, 11) else PLASTIC.of("2a8a4a" if i == 11 else "b8281c"), bevel=.002, fine=1)
        k.box((.115, .030, .016), (-.02, 1.392, .012), PLASTIC.of("1a1c1e"), bevel=.004, fine=2)            # card
        k.box((.085, .005, .003), (-.02, 1.392, .0205), glow("40e070", 1.6), bevel=0, fine=2)
        k.box((.100, .012, .010), (-.20, 1.392, .012), CHROME, bevel=.002, fine=1)                         # receipt
        k.sheet(.060, .080, lambda u, v: .010 * (v + 1) ** 2, (-.20, 1.355, .022), PAPER, (90, 0, 0), nx=2, nz=5, fine=1)
        k.pop()
        k.push((e * .2215, 0, 0), (0, 90 * e, 0))
        for g, (t, c, m) in enumerate((("87", "e8e4d8", BLACK), ("89", "c8841c", WHITE), ("DSL", "1a7a3a", WHITE))):
            x = .005 + g * .145
            k.box((.128, .165, .008), (x, 1.075, .005), PAINT.of(c), bevel=.004)
            k.text(t, .058 if g < 2 else .040, (x, 1.098, .0095), m, font=HEAVY, depth=0, fine=2)
            k.box((.095, .032, .008), (x, 1.022, .010), PLASTIC.of("f0f0ea"), bevel=.004, fine=2)
            k.text("PUSH", .015, (x, 1.022, .0145), DARK, font=SANS, depth=0, fine=1)
        for i, (c, y) in enumerate((("c8281c", .84), ("e8e4d8", .72))):                                   # notices
            k.box((.15 - i * .02, .075, .002), (.10 + i * .05, y, .003), PAPER.of(c), (0, 0, r.uniform(-3, 3)), bevel=0, fine=2)
            for q in range(3):
                k.box((.10 - q * .02, .005, .001), (.10 + i * .05, y + .02 - q * .015, .0045), WHITE if i == 0 else DARK, bevel=0, fine=1)
        k.text(("NO SMOKING", "ENGINE OFF")[n], .017, (.10, .845, .0045), WHITE, font=HEAVY, depth=0, fine=1)
        # The holster, what hangs in it, its hose.
        k.box((.19, .42, .05), (-.31, .98, .014), BLACK, bevel=.010)
        k.box((.13, .20, .03), (-.31, 1.02, .036), DARK.shade(.6), bevel=.006, fine=2)
        grip = PLASTIC.of(("1a1c1e", "1a6a34")[n if e > 0 else 1 - n])
        k.push((-.31, .98, .075), (0, 0, 0))
        k.box((.050, .16, .055), (0, .01, 0), grip, (12, 0, 0), bevel=.014)
        k.tube([(0, .08, .010), (0, .125, .020), (0, .145, -.004), (0, .135, -.040)], .012, CHROME, 10)
        k.tube([(0, .065, .030), (0, .030, .066), (0, -.040, .062), (0, -.070, .022)], .006, STEEL, 8, fine=2)
        k.tube([(0, .045, .020), (0, .010, .046), (0, -.030, .036)], .004, CHROME, 6, fine=1)
        k.cyl(.020, .030, (0, -.080, -.012), CHROME, sides=12, bevel=.004, fine=2)
        k.pop()
        k.tube([(-.31, .89, .062), (-.315, .70, .085), (-.345, .52, .100), (-.395, .43, .100), (-.440, .50, .090), (-.462, .75, .070), (-.460, 1.20, .050), (-.440, 1.62, .040), (-.40, 1.74, .025)], .0165, RUBBER, 10)
        k.pop()
    # Where hands get clean and glass gets less dirty.
    k.box((.36, .74, .36), (0, .54, .95), DARK, bevel=.018)
    k.box((.40, .09, .40), (0, .95, .95), PLASTIC.of("3a3e40"), bevel=.020)
    k.cyl(.105, .012, (0, .999, .95), BLACK, sides=24, bevel=0)
    k.lathe([(.105, 0), (.120, .004), (.120, .012), (.105, .014)], (0, .994, .95), CHROME, sides=24, fine=2)
    k.soft((.17, .09, .13), (.02, 1.015, .95), PAPER.of("d8d0c0"), puff=.4, round_=.5, rough=.012, n=5, fine=2)
    k.box((.22, .26, .13), (0, .62, 1.165), PAINT.of("2a5a8a"), bevel=.010)
    k.text("TOWELS", .032, (0, .69, 1.231), WHITE, font=HEAVY, depth=0, fine=1)
    k.box((.14, .10, .004), (0, .515, 1.225), PAPER.of("6aa0c8"), (12, 0, 0), bevel=0, fine=2)
    k.lathe([(0, .17), (.105, .17), (.128, .44), (.140, .45), (.140, .462), (.120, .458), (.102, .20), (0, .20)], (0, 0, -.85), PLASTIC.of("1f4a9a"), sides=22)
    k.cyl(.114, .004, (0, .385, -.85), Mat("chrome", "5a7a86"), sides=20, bevel=0, fine=2)
    k.tube([(.05, .22, -.86), (.10, .55, -.89), (.145, .86, -.92)], .011, PLASTIC.of("d8b02a"), 8)
    k.push((.030, .30, -.85), (18, 0, -14))
    k.box((.20, .035, .030), (0, 0, 0), BLACK, bevel=.004, fine=2)
    k.pop()
    if n:
        k.lathe([(.032, 0), (.040, .105), (.043, .108), (.043, .114), (0, .116)], (.12, .17, .60), PAPER, sides=14, fine=2)      # somebody's


# --------------------------------------------------------------------------------------------------------------- the chop shop
def panel(k, pts, x, m, thick=.030, face=1):
    """Sheet metal of the side of a car: pts = [z, y], at x."""
    k.push((x, 0, 0), (0, -90, 0))
    k.cut(pts, thick, (0, 0, 0), m, bevel=.007)
    k.pop()


def arch(cz, cy, r_, a0, a1, step=15):
    out = []
    a = a0
    while (a <= a1) if a1 > a0 else (a >= a1):
        out.append((cz + math.cos(math.radians(a)) * r_, cy + math.sin(math.radians(a)) * r_))
        a += step if a1 > a0 else -step
    return out


@prop("car_shell", 1)
def car_shell(k, n):
    """What was a sedan until Tuesday, as it hangs on a lift: no doors, wheels, glass or engine. Its floor is at 0, its nose at -z."""
    r = k.r
    under = DARK.shade(.8)
    w = .80
    for s in (-1, 1):
        front = [(-1.98, .16), (-2.06, .36), (-2.02, .62), (-1.86, .74), (-.62, .83), (-.58, .06), (-.93, .06)] + arch(-1.32, .10, .36, 0, 180)[1:] + [(-1.68, .12)]
        panel(k, front[::-1], s * w, PRIMER if s > 0 else PAINT.of("a89a3a"))
        rear = [(1.02, .06), (.98, .84), (1.30, .87), (2.00, .82), (2.08, .60), (2.02, .18), (1.74, .10)] + arch(1.38, .10, .36, 0, 180)[1:]
        panel(k, rear[::-1], s * w, PRIMER)
        k.box((.09, .13, 1.75), (s * (w - .05), .07, .20), PRIMER.shade(.85), bevel=.018)             # sill
        k.box((.05, .74, .09), (s * (w - .03), .47, .14), PRIMER.shade(.9), bevel=.012)              # what the back door hung on
        for y in (.30, .62):
            for z in (-.565, .195):
                k.box((.05, .055, .035), (s * (w - .01), y, z), STEEL, bevel=.004, fine=2)
        # The roof stands on six.
        k.tube([(s * .76, .80, -.72), (s * .66, 1.10, -.30), (s * .60, 1.26, -.02)], .032, PRIMER, 8)
        k.tube([(s * .77, .80, .14), (s * .68, 1.10, .18), (s * .60, 1.27, .22)], .034, PRIMER, 8)
        k.tube([(s * .76, .84, 1.36), (s * .68, 1.08, 1.10), (s * .60, 1.25, .84)], .045, PRIMER, 8)
        k.tube([(s * .60, 1.265, -.05), (s * .605, 1.29, .30), (s * .60, 1.26, .88)], .026, PRIMER, 8)
        for z, y0 in ((-1.32, .10), (1.38, .10)):                                                     # hubs with nothing on them
            k.lathe([(.36, 0), (.35, .10), (.30, .22), (.20, .26)], (s * (w - .02), y0, z), under, (0, 0, 90 * s), sides=22, arc=180)
            k.cyl(.135, .022, (s * .70, .02, z), Mat("chrome", "8a5a3a"), (0, 0, 90), sides=26, bevel=.003)
            k.cyl(.070, .060, (s * .72, .02, z), CAST, (0, 0, 90), sides=16, bevel=.006)
            for q in range(5):
                a = TAU * q / 5
                k.cyl(.007, .035, (s * .765, .02 + math.cos(a) * .048, z + math.sin(a) * .048), CHROME, (0, 0, 90), sides=6, bevel=0, fine=1)
            k.box((.06, .13, .11), (s * .66, .06, z + .12), Mat("chrome", "6a6258"), bevel=.012, fine=2)
            k.tube([(s * .66 + .034 * math.cos(q * .9), .10 + q * .0085, z + .034 * math.sin(q * .9)) for q in range(44)], .008, PAINT.of("2a3a5a"), 5, fine=1)
            rod(k, (s * .66, .06, z), (s * .25, -.02, z + .05), .024, CAST, 8)
    k.sheet(1.20, .96, lambda u, v: .035 * (1 - u * u) + .02 * (1 - v * v), (0, 1.265, .41), PRIMER, nx=(12, 8, 4)[k.lod], nz=(8, 5, 2)[k.lod], thick=.012)
    k.box((1.56, .045, 3.0), (0, .05, .32), under, bevel=.008)
    k.box((.26, .12, 2.4), (0, .11, .30), under, bevel=.03)
    k.box((1.54, .72, .035), (0, .45, -.62), under, bevel=.01)                                          # firewall
    k.box((1.50, .05, .10), (0, .83, -.60), PRIMER, bevel=.012)
    for s in (-1, 1):
        k.box((.085, .11, 1.42), (s * .46, .18, -1.32), under, bevel=.012)                             # rails, the engine is gone
        k.cyl(.085, .10, (s * .66, .74, -1.28), PRIMER.shade(.9), sides=16, bevel=.01)
        k.cyl(.035, .03, (s * .66, .80, -1.28), CHROME, sides=10, bevel=.004, fine=2)
    k.box((1.42, .09, .07), (0, .60, -1.96), PRIMER.shade(.85), bevel=.012)
    k.box((1.42, .12, .07), (0, .20, -1.96), under, bevel=.012)
    for s in (-1, 1):                                 # eyes out, their plugs hanging
        k.lathe([(.10, 0), (.085, .05), (.05, .08), (0, .085)], (s * .56, .44, -1.93), under, (90, 0, 0), sides=18)
        k.tube([(s * .56, .42, -1.94), (s * .57, .30, -2.02), (s * .54, .20, -2.01)], .006, BLACK, 5, fine=2)
        k.box((.030, .022, .022), (s * .54, .19, -2.01), PLASTIC.of("c8c4b8"), bevel=.003, fine=1)
    k.push((0, .60, -1.10), (0, 0, 0))
    for i in range(5):                                # a harness nobody bothered to take
        x = -.44 + i * .2
        k.tube([(x, .10, .46), (x + r.uniform(-.1, .1), .02, .30), (x + r.uniform(-.2, .2), -.22, .16), (x + r.uniform(-.2, .2), -.34, r.uniform(-.2, .1))], .008, BLACK, 5, fine=0 if i % 2 else 2)
        k.box((.04, .025, .03), (x, .11, .46), PLASTIC.of(("e8e4d8", "2a5a8a", "8a8a2a")[i % 3]), bevel=.004, fine=1)
    k.pop()
    k.cyl(.12, .06, (.46, .72, -.70), BLACK, (90, 0, 0), sides=18, bevel=.01, fine=2)
    # The trunk without a lid, the panel behind it.
    k.box((1.54, .10, .06), (0, .78, 2.02), PRIMER, bevel=.014)
    k.box((1.54, .42, .035), (0, .40, 2.05), PRIMER.shade(.9), bevel=.010)
    k.box((.32, .12, .010), (0, .46, 2.071), under, bevel=.004)
    k.box((1.50, .03, .98), (0, .18, 1.55), under, bevel=.006)
    k.box((1.40, .055, .10), (0, .86, 1.24), PRIMER, bevel=.014)
    k.lathe([(.20, 0), (.205, .02), (.185, .05), (.05, .055), (0, .055)], (.30, .20, 1.62), under, sides=22, fine=2)
    # Inside: seats, dash, the wheel, a bench.
    for s in (-1, 1):
        x = s * .37
        cloth = FABRIC.of("4a4e58")
        k.soft((.48, .15, .50), (x, .32, -.06), cloth, (-6, 0, 0), .35, .3, n=6)
        k.soft((.46, .60, .14), (x, .66, .23), cloth, (14, 0, 0), .35, .3, n=6)
        k.soft((.25, .16, .09), (x, 1.00, .325), cloth.shade(.85), (14, 0, 0), .4, .4, n=4, fine=2)
        for q in (-1, 1):
            k.box((.035, .05, .52), (x + q * .16, .15, -.04), STEEL, bevel=.004, fine=2)
        k.tube([(s * .70, 1.06, .20), (s * .56, .84, .16), (s * .22, .36, .10)], .012, BLACK, 4, fine=2, flat=.2)
    k.soft((1.30, .16, .46), (0, .30, .88), FABRIC.of("44484f"), (-5, 0, 0), .3, .3, n=6)
    k.soft((1.30, .56, .13), (0, .62, 1.14), FABRIC.of("44484f"), (16, 0, 0), .3, .3, n=6)
    k.box((1.44, .20, .30), (0, .70, -.46), PLASTIC.of("26282a"), bevel=.05)
    k.box((.26, .12, .02), (.02, .69, -.30), BLACK, bevel=.004, fine=2)                                  # no radio
    k.tube([(.02, .68, -.29), (.06, .60, -.20), (.0, .52, -.19)], .008, PLASTIC.of("c83a28"), 5, fine=2)
    k.push((-.37, .74, -.27), (-26, 0, 0))
    k.tube([(math.cos(a) * .18, math.sin(a) * .18, 0) for a in [TAU * i / 28 for i in range(28)]], .015, LEATHER.of("1a1a1c"), 8, close=True)
    k.cyl(.055, .04, (0, 0, -.01), PLASTIC.of("2a2c2e"), (90, 0, 0), sides=16, bevel=.01)
    for a in (0, 180, 270):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        rod(k, (0, 0, -.01), (c * .17, s * .17, 0), .010, PLASTIC.of("2a2c2e"), 6, fine=2)
    rod(k, (0, 0, -.03), (0, 0, -.24), .022, BLACK, 8)
    k.pop()
    rod(k, (0, .16, .02), (.02, .40, -.02), .008, CHROME, 8)
    k.ball(.026, (.02, .42, -.02), BLACK, 10)
    # Underneath: the pipe, the tank, the shaft.
    k.tube([(.14, -.03, -.70), (.16, -.05, -.10), (.13, -.05, .70), (.22, -.03, 1.10), (.30, .02, 1.45), (.32, -.02, 1.95)], .026, RUST, 10)
    k.lathe([(0, 0), (.075, .02), (.085, .08), (.085, .42), (.075, .48), (0, .50)], (.15, -.06, .20), RUST, (90, 0, 0), sides=16, squash=(1.2, 1))
    rod(k, (0, -.03, -.55), (0, -.02, 1.30), .035, CAST, 10)
    k.ball(.12, (0, 0, 1.38), CAST, 16, squash=(1, .9, .9))
    k.box((.80, .16, .44), (-.10, .0, .88), Mat("chrome", "4a4a48"), bevel=.04)
    for s in (-1, 1):
        k.text(("ENG 40", "OUT FRI")[s > 0], .085, (s * .8175, .62, -.86 * 1), WHITE, (0, 90 * s, 0), font=SANS, depth=0, fine=1)


@prop("lift_up", 1)
def lift_up(k, n):
    """The two posts with their arms up where `car_shell` hangs, 1.62 over the floor."""
    car_lift(k, 0, 1.24)


@prop("hoist_engine", 1)
def hoist_engine(k, n):
    """An engine on its way out of one car and into another."""
    engine_hoist(k, 0)
    motor(k, (0, .86, .70))
    for s in (-1, 1):
        for z in (.52, .88):
            rod(k, (0, 1.34, .70), (s * .10, 1.12, z), .005, STEEL, 5)
    k.lathe([(0, 0), (.16, 0), (.18, .05), (.175, .052), (.155, .008), (0, .008)], (.02, 0, .72), BLACK, sides=22, fine=2)      # what drips out of it


@prop("door_stack", 1)
def door_stack(k, n):
    """Four doors of four cars, leaning. They lean toward -x."""
    for i, c in enumerate(("c8c0ac", "2a5a50", "8a3428", "3a4260")):
        m = PAINT.of(c)
        k.push((.14 - i * .095, 0, .06 - i * .09), (0, 0, 7 + i * 1.2))
        k.push((0, .04, 0), (0, -90, 0))
        k.cut([(-.50, .06), (-.46, 0), (.44, 0), (.52, .10), (.54, .62), (.47, .62), (.40, .67), (.24, 1.04), (-.44, 1.06), (-.51, .62)], .055, (0, 0, 0), m, bevel=.010,
              holes=False)
        k.pop()
        out = -.032
        k.push((out, .04, 0), (0, -90, 0))
        k.cut([(-.445, .66), (.36, .66), (.215, .995), (-.40, 1.015)], .004, (0, 0, 0), BLACK, bevel=0)         # where glass was
        k.pop()
        for s in (-1, 1):
            k.box((.004, .010, .92), (s * .031, .52, 0), m.shade(.55), bevel=0, fine=2)
            k.box((.006, .035, .90), (s * .031, .28, 0), PLASTIC.of("26282a"), bevel=.002, fine=2)
        k.box((.022, .030, .15), (-.040, .60, .34 if i % 2 == 0 else -.34), CHROME if i != 1 else m.shade(.8), bevel=.007)
        k.box((.016, .42, .74), (.036, .36, 0), PLASTIC.of(("3a3632", "4a4e52", "2a2624", "5a5248")[i]), bevel=.02)              # the card inside
        k.box((.05, .035, .30), (.058, .48, .02), PLASTIC.of("2a2c2e"), bevel=.012, fine=2)
        k.cyl(.075, .010, (.046, .20, .22), BLACK, (0, 0, 90), sides=18, bevel=.002, fine=2)
        k.tube([(0, .52, -.50), (0, .46, -.58), (.01, .30, -.60)], .009, BLACK, 5, fine=2)
        for y in (.22, .60):
            k.box((.035, .055, .05), (0, y + .02, -.525), STEEL, bevel=.004, fine=2)
        k.pop()


@prop("hood_stack", 1)
def hood_stack(k, n):
    """Two hoods and a trunk lid, on the floor."""
    for i, (c, w, d, a, x) in enumerate((("b8b4a8", 1.34, .98, 11, 0), ("2a4a68", 1.28, .94, -7, .03), ("6a2820", 1.22, .66, 21, -.05))):
        m = PAINT.of(c)
        k.push((x, .10 + i * .085, x), (3 - i * 2, a, 2 - i))
        k.sheet(w, d, lambda u, v: .045 * (1 - u * u) + .02 * (1 - v * v) + (.012 if abs(u) < .32 and i != 2 else 0), (0, 0, 0), m, nx=20, nz=10, thick=.012)
        for s in (-1, 1):
            k.box((.045, .025, d * .84), (s * w * .33, -.010, 0), m.shade(.6), bevel=.006, fine=2)
        k.box((w * .7, .025, .045), (0, .004, d * .36), m.shade(.6), bevel=.006, fine=2)
        if i == 1:
            k.box((.36, .035, .20), (0, .080, -.08), BLACK, bevel=.012)
            for q in range(5):
                k.box((.30, .008, .012), (0, .100, -.14 + q * .030), m.shade(.7), bevel=.002, fine=1)
        k.pop()
    k.text("SOLD", .16, (.12, .345, .06), WHITE, (-88, 21, 0), font=HEAVY, depth=0, fine=2)


@prop("bumper_rack", 1)
def bumper_rack(k, n):
    """Three bumpers and eight plates on what was a fence. The wall is at z = 0, the foot of the lowest one at 0."""
    for i, (m, w) in enumerate(((CHROME, 1.62), (PAINT.of("d8d0b8"), 1.56), (PLASTIC.of("3a3c3e"), 1.66))):
        y = .10 + i * .42
        path = [(-w / 2, .02), (-w / 2 + .03, .07), (-w / 2 + .14, .115), (-w / 4, .135), (0, .142), (w / 4, .135), (w / 2 - .14, .115), (w / 2 - .03, .07), (w / 2, .02)]
        rings = []
        for j, (px, pz) in enumerate(path):
            b = path[min(j + 1, 8)][0] - path[max(j - 1, 0)][0], path[min(j + 1, 8)][1] - path[max(j - 1, 0)][1]
            q = math.hypot(*b)
            nx, nz = -b[1] / q, b[0] / q
            rings.append([(px + nx * o, y + h, pz + nz * o + .02) for h, o in ((-.065, -.012), (-.070, .010), (-.030, .030), (.030, .030), (.070, .010), (.065, -.012))])
        k.loft(rings, m, angle=40)
        for s in (-1, 1):
            k.box((.045, .035, .13), (s * w * .28, y - .02, .065), STEEL, bevel=.004)
            k.tube([(s * w * .28, y - .085, .02), (s * w * .28, y - .10, .10), (s * w * .28, y - .06, .19)], .008, STEEL, 6, fine=2)
        if i == 0:
            for s in (-1, 1):
                k.box((.05, .17, .035), (s * .34, y, .192), CHROME, bevel=.014, fine=2)
        if i == 1:
            k.box((1.44, .025, .006), (0, y + .0, .193), BLACK, bevel=.002, fine=2)
        if i == 2:
            k.box((.30, .06, .006), (.0, y, .193), DARK.shade(.5), bevel=.002, fine=2)
    say = ("RAIN 40", "7KD 218", "TOW ME", "B44 09F", "SEALION", "0 REGRET", "C81 77K", "LUV CRAB")
    tint = (("e8e8e0", "1f3a6a"), ("d8b02a", "1a1a1c"), ("2a5a9a", "f0f0ea"), ("e8e8e0", "2a5a3a"))
    for i, t in enumerate(say):
        a, b = tint[i % 4]
        k.push((-.51 + i % 4 * .34, 1.42 + i // 4 * .20, .010), (0, 0, k.r.uniform(-5, 5)))
        k.box((.305, .152, .003), (0, 0, 0), PAINT.of(a), bevel=.001)
        k.box((.290, .004, .002), (0, .070, .0015), PAINT.of(b), bevel=0, fine=1)
        k.text(t, .066, (0, -.012, .002), PAINT.of(b), font=HEAVY, depth=0, fine=1, width=.27)
        k.text("CASCARA", .020, (0, .052, .002), PAINT.of(b), font=SANS, depth=0, fine=1)
        for s in (-1, 1):
            k.screw((s * .085, .064, .002), .005, CHROME, (90, 0, 0))
        k.pop()


@prop("spool_table", 1)
def spool_table(k, n):
    """A cable spool on its side is a table: the list, a mug, the scanner that says who is coming."""
    wood = Mat("wood", "a08058")
    for y, rad in ((.045, .385), (.735, .40)):
        for i in range(7):
            x = (i - 3) * .114
            half = math.sqrt(max(rad * rad - (abs(x) - .02) ** 2, .003))
            k.box((.108, .038, half * 2), (x, y, 0), wood.shade((.9, 1, .82, 1.06, .95, .86, 1)[i]), bevel=.004)
        k.tube([(math.cos(a) * rad, y, math.sin(a) * rad) for a in [TAU * i / 32 for i in range(32)]], .012, STEEL, 5, close=True, fine=2)
    for i in range(14):
        a = TAU * i / 14
        k.box((.062, .66, .020), (math.cos(a) * .15, .39, math.sin(a) * .15), wood.shade(.7 + .05 * (i % 4)), (0, 90 - math.degrees(a), 0), bevel=.002)
    for i in range(4):
        a = math.radians(45 + i * 90)
        k.bolt((math.cos(a) * .25, .757, math.sin(a) * .25), .014, STEEL)
    k.lathe([(.05, 0), (.055, .002), (.048, .002)], (0, .754, 0), BLACK, sides=16, fine=2)
    y = .754
    k.push((.05, y, -.05), (0, 17, 0))
    k.box((.24, .006, .32), (0, .003, 0), Mat("wood", "6a4a2a"), bevel=.002)
    k.box((.215, .003, .285), (0, .0075, .008), PAPER, bevel=0)
    k.box((.10, .012, .035), (0, .014, -.142), CHROME, bevel=.004)
    for i in range(9):
        k.box((.15 - (i * 7 % 4) * .018, .0006, .004), (-.015, .0094, -.09 + i * .024), DARK, bevel=0, fine=1)
        k.box((.012, .0006, .012), (-.095, .0094, -.09 + i * .024), DARK if i > 3 else PAINT.of("b8281c"), bevel=0, fine=1)
    k.pop()
    k.push((-.20, y, .20))
    k.lathe([(0, .004), (.038, .004), (.041, .010), (.041, .092), (.044, .095), (.038, .094), (.036, .012), (0, .012)], (0, 0, 0), WHITE, sides=22)
    k.tube([(.040, .078, 0), (.066, .074, 0), (.070, .048, 0), (.060, .028, 0), (.040, .024, 0)], .006, WHITE, 8)
    k.cyl(.0365, .003, (0, .074, 0), Mat("paint", "2a1608"), sides=20, bevel=0, fine=2)
    k.pop()
    k.push((-.12, y, -.25), (0, 29, 0))
    k.box((.24, .11, .10), (0, .060, 0), PLASTIC.of("2a2e30"), bevel=.012)
    k.box((.09, .035, .004), (-.05, .080, .050), glow("ff8a30", .9), bevel=0)
    k.text("462.550", .018, (-.05, .080, .0525), DARK, font=SANS, depth=0, fine=1)
    for i in range(6):
        k.box((.070, .003, .003), (.062, .040 + i * .010, .051), BLACK, bevel=0, fine=1)
    for i in range(3):
        k.cyl(.009, .012, (-.082 + i * .032, .036, .054), CHROME, (90, 0, 0), sides=10, bevel=.002, fine=2)
    rod(k, (-.09, .115, -.03), (-.14, .45, -.05), .0028, CHROME, 6)
    k.pop()
    k.box((.11, .022, .055), (.26, y + .011, .16), PAPER.of("c83a28"), (0, 40, 0), bevel=.003, fine=2)          # matches
    k.lathe([(.045, 0), (.050, .018), (.046, .018), (.040, .006), (0, .006)], (.22, y, .24), STEEL, sides=18, fine=2)


@prop("tube_light", 1)
def tube_light(k, n):
    """Hanging by two chains from whatever is up there; its tubes are at 0."""
    k.loft([[(x, y, z) for y, z in ((-.005, -.115), (.035, -.055), (.055, -.030), (.055, .030), (.035, .055), (-.005, .115), (.003, .115), (.026, .050), (.026, -.050), (.003, -.115))] for x in (-.75, .75)], PAINT.of("c8ccc8"))
    for s in (-1, 1):
        k.box((.012, .055, .16), (s * .75, .028, 0), PAINT.of("a8aca8"), bevel=.004)
        k.cyl(.013, 1.40, (0, -.002, s * .042), glow("e0f4e8", 3.6), (0, 0, 90), sides=10, bevel=0)
        for e in (-1, 1):
            k.box((.030, .045, .032), (e * .715, .006, s * .042), WHITE, bevel=.004, fine=2)
        links = (70, 24, 0)[k.lod]
        if links:
            for i in range(links):
                y = .06 + i * 4.5 / links
                k.box((.010, 4.5 / links * 1.1, .003), (s * .60, y + 2.25 / links, 0), STEEL, (0, 90 * (i % 2), 0), bevel=0)
        else:
            rod(k, (s * .60, .05, 0), (s * .60, 4.56, 0), .004, STEEL, 4)
    k.tube([(.2, .06, 0), (.26, .9, .04), (.30, 2.4, -.03), (.34, 4.5, 0)], .006, BLACK, 5, fine=2)


@prop("yard_office", 1)
def yard_office(k, n):
    """Half a shipping container somebody sits in: a window to +z, the hatch with a sign to -x. 2.3 x 2.55 x 5.2."""
    r = k.r
    m = PAINT.of("2a4a72")
    X, Y, Z = 1.15, 2.55, 2.6
    k.box((2 * X - .10, Y - .16, 2 * Z - .10), (0, Y / 2, 0), m.shade(.8), bevel=0)
    for s in (-1, 1):                                 # the folds of its long sides
        pts, folds = [], (19, 19, 10)[k.lod]
        step = (2 * Z - .24) / folds
        for i in range(folds):
            z = -Z + .12 + i * step
            pts += [(z, .0), (z + step * .30, .0), (z + step * .45, .036), (z + step * .85, .036)]
        pts.append((Z - .12, 0))
        k.loft([[(s * (X - .048 + o), y, z) for y in (.14, Y - .14)] for z, o in (pts if s > 0 else pts[::-1])], m, caps=False, close=False, angle=20)
    folds = 9
    for sz in (-1, 1):
        for i in range(folds):
            x = -X + .20 + i * (2 * X - .4) / (folds - 1)
            if sz > 0 and abs(x + .1) < .75:
                continue
            k.box((.12, Y - .30, .035), (x, Y / 2, sz * (Z - .038)), m, bevel=.010)
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.box((.12, Y, .12), (sx * (X - .06), Y / 2, sz * (Z - .06)), m.shade(.85), bevel=.008)
            for y in (.06, Y - .06):
                k.box((.165, .12, .175), (sx * (X - .075), y, sz * (Z - .08)), CAST.of("5a6472"), bevel=.012)
                k.box((.170, .055, .075), (sx * (X - .075), y, sz * (Z - .08)), BLACK, bevel=.01, fine=2)
        for y in (.08, Y - .07):
            k.box((.10, .12, 2 * Z - .2), (sx * (X - .05), y, 0), m.shade(.85), bevel=.008)
    for sz in (-1, 1):
        for y in (.08, Y - .07):
            k.box((2 * X - .2, .12, .10), (0, y, sz * (Z - .05)), m.shade(.85), bevel=.008)
    # The window, light behind blinds.
    z = Z + .005
    k.box((1.10, .92, .05), (.10, 1.55, z - .02), DARK, bevel=.006)
    k.box((.98, .80, .010), (.10, 1.55, z + .008), glow("ffd898", 1.35), bevel=0)
    for i in range(11):
        k.box((.96, .012, .022), (.10, 1.20 + i * .072, z + .020), PAINT.of("d8d0b8"), (28, r.uniform(-1, 1), r.uniform(-.8, .8) if i != 4 else 5), bevel=0, fine=0 if i % 2 else 2)
    k.box((.040, .82, .050), (.10, 1.55, z + .018), DARK, bevel=.006)
    k.box((1.16, .045, .13), (.10, 1.075, z + .05), STEEL, bevel=.006)
    for i in range(6):
        rod(k, (-.38 + i * .192, 1.12, z + .075), (-.38 + i * .192, 1.98, z + .075), .009, BLACK, 6)
    k.lathe([(.030, 0), (.034, .085), (.028, .084), (.026, .008), (0, .008)], (.46, 1.098, z + .055), PAPER, sides=12, fine=2)
    # On its side, a door cut in and a board with the rules.
    k.push((-X - .008, 0, 0), (0, -90, 0))            # x along the container (+x is toward +z of it), z out
    k.box((.92, 2.02, .045), (-1.15, 1.13, 0), m.shade(1.15), bevel=.008)
    k.box((.84, 1.94, .02), (-1.15, 1.13, .026), m.shade(1.05), bevel=.006)
    k.box((.30, .30, .006), (-1.15, 1.72, .040), PAPER.of("d8d0b8"), (0, 0, -3), bevel=0, fine=2)
    k.text("KNOCK", .060, (-1.15, 1.76, .0445), PAINT.of("a8241c"), (0, 0, -3), font=HEAVY, depth=0, fine=2)
    k.text("THEN WAIT", .030, (-1.15, 1.68, .0445), DARK, (0, 0, -3), font=SANS, depth=0, fine=1)
    k.tube([(-.80, 1.02, .04), (-.80, 1.02, .085), (-.80, 1.18, .085), (-.80, 1.18, .04)], .012, CHROME, 8)
    for y in (.45, 1.80):
        k.cyl(.022, .14, (-1.61, y, .03), STEEL, sides=10, bevel=.003, fine=2)
    k.box((.08, .11, .05), (-.80, 1.36, .045), STEEL, bevel=.008, fine=2)
    k.box((1.25, .38, .014), (1.20, 1.90, .022), PAINT.of("e0d8bc"), bevel=.003)
    k.text("CASH. NO NAMES.", .080, (1.20, 1.98, .030), DARK, font=HEAVY, depth=0, fine=2, width=1.05)
    k.text("NO TEST DRIVES", .070, (1.20, 1.83, .030), PAINT.of("a8241c"), font=HEAVY, depth=0, fine=2, width=.9)
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.screw((1.20 + sx * .58, 1.90 + sy * .15, .030), .010, CHROME, (90, 0, 0))
    k.text("LTU 440 217 3", .11, (.55, 2.26, .006), WHITE.shade(.85), font=SANS, depth=0, fine=2)
    k.pop()
    # What air gets in with, what it gets warm with.
    k.box((.62, .42, .30), (-.62, 1.62, -Z - .12), PAINT.of("c8c4b4"), bevel=.012)
    for i in range(10):
        k.box((.52, .010, .012), (-.62, 1.46 + i * .035, -Z - .272), DARK, bevel=0, fine=1)
    k.cyl(.055, .50, (.55, Y + .20, -1.6), STEEL, sides=12)
    k.lathe([(.055, 0), (.11, .02), (.10, .05), (0, .10)], (.55, Y + .44, -1.6), STEEL, sides=14)
    k.tube([(.9, Y - .05, 1.9), (.9, Y + .35, 1.9), (.9, Y + 1.25, 1.9)], .014, STEEL, 6)
    for i in range(4):
        rod(k, (.9 - .24 + i * .02, Y + .75 + i * .14, 1.9), (.9 + .24 - i * .02, Y + .75 + i * .14, 1.9), .005, STEEL, 5, fine=2)


# --------------------------------------------------------------------------------------------------------------- walls of the hideout
@f_("wall_shelf", 3)
def wall_shelf(k, n):
    """Two boards on iron with what somebody reads. The wall is at z = 0, the lower board at 0."""
    wood = Mat("wood", "9a7048")
    w = 2.0
    for y in (0, .45):
        k.box((w, .036, .235), (0, y, .128), wood, bevel=.004)
        for s in (-1, 1):
            k.box((.030, .20, .006), (s * .78, y - .10, .005), BLACK, bevel=.001)
            k.box((.030, .006, .21), (s * .78, y - .021, .108), BLACK, bevel=.001)
            k.tube([(s * .78, y - .17, .010), (s * .78, y - .13, .050), (s * .78, y - .05, .130), (s * .78, y - .024, .190)], .006, BLACK, 6, fine=2)
    if n == 0:
        book_row(k, -.96, .30, .018, .215, tall=.40)
        book_row(k, -.96, .72, .468, .215, tall=.36)
    elif n == 1:
        book_row(k, -.10, .96, .018, .215, tall=.40)
        book_row(k, -.96, .10, .468, .215, tall=.36)
    else:
        book_row(k, -.96, .96, .018, .215, tall=.40)
        book_row(k, -.50, .96, .468, .215, tall=.36)
    # A glass float, a radio, a plant that forgives.
    fx, fy = ((.52, .018), (-.60, .018), (-.74, .468))[n]
    k.ball(.085, (fx, fy + .083, .13), Mat("chrome", "5a9a80", glass=True), 24)
    for q in range(6):
        a = TAU * q / 6
        k.tube([(fx + math.cos(a) * math.cos(b) * .087, fy + .083 + math.sin(b) * .087, .13 + math.sin(a) * math.cos(b) * .087) for b in [math.radians(x) for x in range(-80, 81, 20)]], .0028, Mat("fabric", "a08a5a"), 4, fine=2)
    if n < 2:
        px, py = ((.86, .468), (.60, .468))[n]
        k.lathe([(0, 0), (.055, 0), (.072, .11), (.080, .112), (.080, .128), (.068, .126), (.064, .10), (0, .10)], (px, py, .125), Mat("paint", "a8583a"), sides=18)
        for i in range(16 if k.lod == 0 else 9):
            a = i * 2.4
            l = .10 + (i * 7 % 5) * .035
            k.push((px, py + .10, .125), (0, math.degrees(a), 0))
            k.loft([[(-q, y, z), (0, y + .004, z), (q, y, z)] for q, y, z in ((.003, 0, 0), (.016, .06, l * .35), (.018, .05, l * .7), (.003, -.02 - l * .3, l))], FABRIC.of(("3a6a34", "2f5a30", "4a7a3c")[i % 3]), caps=False, close=False)
            k.pop()


@f_("sill_plants", 3)
def sill_plants(k, n):
    """What stands in a window: herbs, a cactus, something in a can."""
    pots = (("a8583a", 0), ("d8d4c8", 1), ("2a6a7a", 2))
    for i in range(3 if n != 1 else 2):
        c, kind = pots[(i + n) % 3]
        x = (i - 1) * .17 if n != 1 else (i - .5) * .22
        if kind == 1:
            k.cyl(.042, .105, (x, .0525, 0), STEEL, sides=18, bevel=.002)
            k.cyl(.0425, .070, (x, .052, 0), PAPER.of("c83a28"), sides=18, bevel=0, fine=2)
            k.text("CLAMS", .020, (x, .055, .0432), WHITE, font=HEAVY, depth=0, fine=1)
        else:
            k.lathe([(0, 0), (.038, 0), (.050, .078), (.056, .080), (.056, .094), (.047, .093), (.044, .075), (0, .075)], (x, 0, 0), PAINT.of(c), sides=18)
        if kind == 2:                                 # it has never been watered and does not care
            k.lathe([(0, 0), (.026, .004), (.034, .05), (.031, .10), (.018, .128), (0, .134)], (x, .076, 0), FABRIC.of("4a7a44"), sides=14)
            for q in range(10):
                a = TAU * q / 10
                k.tube([(x + math.cos(a) * u, .076 + y, math.sin(a) * u) for u, y in ((.029, .004), (.037, .05), (.034, .10), (.019, .128))], .0030, FABRIC.of("6a9a58"), 4, fine=2)
            k.ball(.010, (x + .004, .214, 0), PAINT.of("e86a8a"), 10, fine=2)
        else:
            for q in range((22, 12, 7)[k.lod]):
                a, tilt = q * 2.399, .25 + (q * 5 % 7) / 9
                h = .09 + (q * 3 % 5) * .018
                bx, bz = math.cos(a) * tilt * .10, math.sin(a) * tilt * .10
                k.tube([(x, .078, 0), (x + bx * .5, .078 + h * .6, bz * .5), (x + bx, .078 + h, bz)], .0016, FABRIC.of("5a7a3a"), 3, fine=1)
                k.push((x + bx, .078 + h, bz), (r_(q) * 40, math.degrees(a), 25))
                k.loft([[(-u, 0, z), (0, .003, z), (u, 0, z)] for u, z in ((.002, -.016), (.014, -.004), (.013, .010), (.002, .024))], FABRIC.of(("3a7a34", "4f8a3f", "2f6a34")[q % 3]), caps=False, close=False)
                k.pop()


def r_(q):
    return ((q * 7919) % 13) / 6.5 - 1


@f_("cell_door", 1)
def cell_door(k, n):
    """The door in the bars of a cell, drawn by src/view/jail_view.gd: its hinge at 0, the rest of it along +x, .78 x 1.98."""
    bar = PAINT.of("4a5052")
    W, H = .78, 1.98
    for x in (.035, W - .035):
        k.box((.05, H - .04, .05), (x, H / 2 + .02, 0), bar, bevel=.006)
    for y in (.06, 1.12, H - .03):
        k.box((W - .07, .055, .044), (W / 2, y, 0), bar, bevel=.005)
    for i in range(1, 6):
        k.cyl(.014, H - .10, (W * i / 6, H / 2, 0), bar, sides=10, bevel=0)
        for y in (.06, 1.12, H - .03):
            k.cyl(.020, .064, (W * i / 6, y, 0), bar.shade(1.15), sides=8, bevel=.003, fine=1)
    for y in (.35, 1.62):
        k.cyl(.024, .15, (.004, y, 0), STEEL, sides=12, bevel=.004)
        k.cyl(.028, .010, (.004, y, 0), CHROME, sides=12, bevel=.002, fine=1)
    k.box((.16, .24, .09), (W - .09, 1.08, 0), STEEL.of("7a7e7c"), bevel=.008)
    for s in (-1, 1):
        k.cyl(.026, .010, (W - .09, 1.10, s * .048), CHROME, (90, 0, 0), sides=16, bevel=.003, fine=2)
        k.box((.007, .026, .003), (W - .09, 1.095, s * .0545), BLACK, bevel=0, fine=1)
        for sx in (-1, 1):
            for sy in (-1, 1):
                k.cyl(.007, .006, (W - .09 + sx * .064, 1.08 + sy * .104, s * .0465), CHROME, (90, 0, 0), sides=6, bevel=0, fine=1)
    k.tube([(W - .21, .98, .02), (W - .21, .98, .075), (W - .21, 1.20, .075), (W - .21, 1.20, .02)], .010, CHROME, 8)
