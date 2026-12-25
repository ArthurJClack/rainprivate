"""A cell of the city jail, src/pop/jail.gd: painted block, bars with a sliding door, a bunk, the steel thing with a sink on it."""
import math

from kit import CHROME, FABRIC, PAINT, PAPER, PLASTIC, STEEL, Mat, glow
from .rough import WHITE
from .shops import BLACK, f_
from .tools import rod

BLOCK = PAINT.of("a9ab9f")
LOWER = PAINT.of("6f7f78")
JOINT = PAINT.of("7d7f75")
BAR = PAINT.of("4a5052")
MARK = PAINT.of("3a3a38")
SANS = "C:/Windows/Fonts/arialbd.ttf"


def courses(k, n):
    """The joints between the blocks at the back, and what people scratched into them."""
    k.box((2.04, 2.5, .05), (0, 1.25, -1.025), BLOCK, bevel=0)
    k.box((2.04, 1.10, .004), (0, .55, -.999), LOWER, bevel=0)
    k.box((2.04, .025, .005), (0, 1.11, -.999), BLACK, bevel=0, fine=2)
    for i in range(1, 12):
        k.box((2.04, .007, .003), (0, i * .2045, -.996), JOINT if i > 5 else LOWER.shade(.7), bevel=0, fine=2)
        for j in range(6):
            x = -1.02 + (j + (.5 if i % 2 else 0)) * .408
            if -1.0 < x < 1.0:
                k.box((.007, .2045, .003), (x, (i - .5) * .2045, -.996), JOINT if i > 5 else LOWER.shade(.7), bevel=0, fine=1)
    # Days, in fives.
    r = k.r
    for group in range(3 + n * 2):
        gx, gy = .12 + (group % 4) * .115, 1.62 - (group // 4) * .10
        for q in range(4):
            k.box((.0045, .060, .002), (gx + q * .016, gy + r.uniform(-.004, .004), -.9945), MARK, (0, 0, r.uniform(-6, 6)), bevel=0, fine=1)
        k.box((.080, .0045, .002), (gx + .024, gy, -.9940), MARK, (0, 0, 24), bevel=0, fine=1)
    say = (("GULLS KNOW", "RAY WAS HERE"), ("CALL YOUR MOTHER", "40 TICKETS"), ("NOT MY BOAT", "SOUP = LIE"), ("STILL RAINING", "J + M"))[n]
    k.text(say[0], .052, (.32, 1.86, -.9950), MARK, (0, 0, 3), font=SANS, depth=0, fine=1)
    k.text(say[1], .036, (.50, 1.30, -.9950), MARK, (0, 0, -5), font=SANS, depth=0, fine=1)


def bars(k, n):
    z = 1.0
    for y, h in ((.06, .08), (1.12, .05), (2.0, .05), (2.38, .08)):
        k.box((2.04, h, .05), (0, y, z), BAR, bevel=.006)
    for i in range(15):
        x = -.98 + i * .14
        k.cyl(.014, 2.30, (x, 1.22, z), BAR, sides=10, bevel=0)
        for y in (1.12, 2.0):
            k.cyl(.020, .062, (x, y, z), BAR.shade(1.15), sides=8, bevel=.003, fine=1)
    # The part that slides: its frame, the track it hangs from, the lock.
    for x in (.16, .94):
        k.box((.06, 2.0, .06), (x, 1.0, z), BAR, bevel=.006)
    k.box((1.70, .10, .05), (.16, 2.10, z + .035), STEEL.of("6a6e70"), bevel=.006)
    for x in (.32, .78):
        k.cyl(.045, .022, (x, 2.045, z + .068), STEEL, (90, 0, 0), sides=16, bevel=.004)
        k.box((.05, .12, .012), (x, 1.99, z + .040), STEEL, bevel=.002, fine=2)
    k.box((.16, .24, .09), (.24, 1.08, z + .02), STEEL.of("7a7e7c"), bevel=.008)
    k.cyl(.026, .012, (.24, 1.10, z + .070), CHROME, (90, 0, 0), sides=16, bevel=.003, fine=2)
    k.box((.007, .026, .003), (.24, 1.095, z + .0775), BLACK, bevel=0, fine=1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.cyl(.007, .006, (.24 + sx * .064, 1.08 + sy * .104, z + .067), CHROME, (90, 0, 0), sides=6, bevel=0, fine=1)
    k.box((.36, .025, .10), (.56, 1.06, z), STEEL.of("6a6e70"), bevel=.004)      # where the tray goes through
    # Its number, the card with a name.
    k.box((.17, .17, .006), (-.60, 2.19, z + .030), PAINT.of("e8e6da"), bevel=.002)
    k.text("ABCD"[n] + "0" + str(n + 2), .070, (-.60, 2.19, z + .0335), BLACK, font=SANS, depth=0, fine=2)
    k.box((.13, .08, .004), (-.30, 2.20, z + .030), STEEL, bevel=.001, fine=2)
    k.box((.11, .06, .002), (-.30, 2.20, z + .033), PAPER, bevel=0, fine=2)
    for q in range(3):
        k.box((.08 - q * .016, .005, .001), (-.305 - q * .008, 2.215 - q * .014, z + .0345), BLACK, bevel=0, fine=1)


def bunk(k, n):
    x, z = -.6, -.04
    frame = PAINT.of("5a6462")
    for s in (-1, 1):
        k.box((.035, .10, 1.92), (x + s * .392, .42, z), frame, bevel=.004)
    for i in range(9):
        k.box((.76, .010, .045), (x, .445, z - .86 + i * .215), frame, bevel=.001, fine=2)
    for zz in (-.92, .84):
        k.box((.82, .10, .035), (x, .42, zz), frame, bevel=.004)
        k.box((.040, .40, .040), (x + .37, .20, zz), frame, bevel=.004)
        k.box((.10, .010, .10), (x + .37, .006, zz), frame, bevel=.002, fine=1)
        for sy in (-1, 1):
            k.cyl(.008, .008, (x + .37 + sy * .035, .014, zz), CHROME, sides=6, bevel=0, fine=1)
    k.soft((.78, .12, 1.86), (x, .510, z), FABRIC.of("5b6470"), puff=.06, round_=.25, n=8)
    for i in range(7):
        k.box((.781, .003, .006), (x, .5705, z - .78 + i * .26), FABRIC.of("3f4650"), bevel=0, fine=1)
    k.soft((.52, .10, .33), (x + (0, .04, -.05, 0)[n], .605, -.76), FABRIC.of("d8d6cc"), (0, (0, 8, -14, 3)[n], 0), .3, .45, n=6)
    wool = FABRIC.of("6a3a24")
    if n == 0:                                        # tight, the way it was handed out
        k.soft((.80, .030, 1.05), (x, .580, .34), wool, puff=.06, round_=.4, rough=.002, n=8)
        k.box((.802, .004, .08), (x, .5965, .72), FABRIC.of("c8b890"), bevel=0, fine=2)
    elif n == 1:                                      # kicked to the foot
        k.soft((.74, .10, .42), (x - .02, .610, .62), wool, (0, 10, 0), .35, .5, rough=.022, n=9)
        k.soft((.50, .07, .30), (x + .08, .600, .34), wool.shade(.9), (0, -18, 0), .3, .5, rough=.018, n=7)
    elif n == 2:                                      # folded, two sheets on it
        for i in range(3):
            k.soft((.44, .035, .34), (x, .588 + i * .036, .66), (wool, FABRIC.of("d8d6cc"), FABRIC.of("c8c6bc"))[i], (0, i * 3 - 2, 0), .12, .4, n=5)
    else:
        k.soft((.78, .034, 1.24), (x + .03, .584, .24), wool, (0, 4, 0), .1, .4, rough=.010, n=9)
        k.soft((.12, .30, .80), (x + .40, .44, .34), wool, puff=.15, round_=.4, rough=.010, n=6)
    for s in (-1, 1):                                 # what they came with has no laces
        k.push((-.30 + s * .055, .0, .66 + s * .03), (0, 8 * s + n * 14, 0))
        k.soft((.090, .055, .25), (0, .030, 0), PLASTIC.of("d86a28"), puff=.15, round_=.5, n=5)
        k.box((.092, .014, .255), (0, .008, 0), PLASTIC.of("e8e4d8"), bevel=.005, fine=2)
        k.pop()


def sink(k):
    """One piece of steel: the bowl, the sink on top of it, a button for each, a mirror that can't break."""
    x = .72
    m = STEEL.of("a4a8a8")
    k.lathe([(.13, 0), (.125, .10), (.13, .25), (.185, .36), (.195, .40), (.190, .415), (.150, .412), (.120, .33), (.06, .24), (0, .23)], (x, 0, -.72), m, sides=24, squash=(.95, 1.2))
    k.box((.38, .80, .16), (x, .40, -.92), m, bevel=.010)
    k.box((.38, .16, .26), (x, .80, -.87), m, bevel=.014)
    k.lathe([(.120, 0), (.112, -.012), (.075, -.05), (.018, -.062), (0, -.062)][::-1], (x, .886, -.855), m.shade(.75), sides=20, squash=(1, .72))
    k.cyl(.010, .003, (x, .826, -.855), BLACK, sides=10, bevel=0, fine=1)
    for i, c in enumerate(("2456a8", "b8281c")):
        k.cyl(.016, .018, (x - .05 + i * .10, .888, -.955), CHROME, sides=12, bevel=.003, fine=2)
        k.cyl(.006, .002, (x - .05 + i * .10, .8985, -.955), PLASTIC.of(c), sides=8, bevel=0, fine=1)
    k.tube([(x, .88, -.965), (x, .925, -.955), (x, .925, -.915)], .008, CHROME, 8, fine=2)
    k.box((.030, .030, .012), (x + .12, .60, -.836), CHROME, bevel=.004, fine=2)
    k.box((.30, .38, .010), (x, 1.40, -.992), STEEL.of("c0c4c6"), bevel=.003)
    k.box((.27, .35, .004), (x, 1.40, -.985), CHROME.of("d0d4d6"), bevel=0, fine=2)
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.cyl(.006, .004, (x + sx * .14, 1.40 + sy * .18, -.985), CHROME, (90, 0, 0), sides=6, bevel=0, fine=1)
    k.cyl(.052, .100, (.955, .56, -.60), PAPER, (0, 0, 90), sides=18, bevel=.004, fine=2)
    k.cyl(.020, .102, (.955, .56, -.60), PLASTIC.of("8a7458"), (0, 0, 90), sides=10, bevel=0, fine=1)


@f_("cell", 4)
def cell(k, n):
    """Whoever sleeps lies at x = -.6 with the back at .57, whoever is awake stands at .45, .62. The bars are at +z."""
    side = PAINT.of("9da094")
    for s in (-1, 1):
        k.box((.08, 2.5, 2.1), (s * 1.06, 1.25, 0), side, bevel=0)
        k.box((.004, 1.10, 2.04), (s * 1.018, .55, -.02), LOWER, bevel=0, fine=2)
        for i in range(1, 12):
            k.box((.003, .007, 2.04), (s * 1.0165 if i < 6 else s * 1.0185, i * .2045, -.02), JOINT if i > 5 else LOWER.shade(.7), bevel=0, fine=1)
    k.box((2.2, .08, 2.1), (0, 2.46, 0), side, bevel=0)
    courses(k, n)
    bars(k, n)
    bunk(k, n)
    sink(k)
    # Light behind wire, air behind a plate with holes, a drain.
    k.box((.56, .045, .18), (0, 2.40, -.3), STEEL.of("8a8e8c"), bevel=.006)
    k.box((.48, .010, .11), (0, 2.374, -.3), glow("fff2cc", 1.3), bevel=0)
    for i in range(7):
        rod(k, (-.24 + i * .08, 2.364, -.385), (-.24 + i * .08, 2.364, -.215), .0028, STEEL, 4, fine=1)
    k.box((.34, .20, .010), (-.55, 2.18, -.993), STEEL.of("8a8e8c"), bevel=.002)
    for i in range(8):
        for j in range(4):
            k.cyl(.008, .002, (-.55 - .126 + i * .036, 2.18 - .054 + j * .036, -.987), BLACK, (90, 0, 0), sides=6, bevel=0, fine=1)
    k.cyl(.060, .004, (.35, .003, -.10), STEEL.of("6a6e70"), sides=18, bevel=0, fine=2)
    for i in range(5):
        k.box((.080, .002, .006), (.35, .006, -.132 + i * .016), BLACK, bevel=0, fine=1)
    # Rules nobody reads, and what helps the time pass.
    k.box((.21, .28, .002), (-.72, 1.52, -.995), PAPER, bevel=0)
    k.text("RULES", .028, (-.72, 1.625, -.9935), PAINT.of("a8241c"), font=SANS, depth=0, fine=1)
    for i in range(8):
        k.box((.16 - (i * 37 % 5) * .014, .005, .001), (-.73, 1.585 - i * .024, -.9935), BLACK, bevel=0, fine=1)
    k.push((.10 + n * .05, 0, .10 + n * .12), (0, 30 + n * 50, 0))
    if n % 2 == 0:
        k.box((.15, .024, .21), (0, .012, 0), PAPER, bevel=.002, fine=2)
        k.box((.152, .003, .212), (0, .0255, 0), PAINT.of(("a8441c", "2a5a7a")[n // 2]), bevel=0, fine=2)
        k.text(("THE LONG TIDE", "KNOTS FOR ALL")[n // 2], .014, (0, .0275, -.04), WHITE, (-90, 0, 0), font=SANS, depth=0, fine=1)
    else:
        k.box((.34, .012, .24), (0, .008, 0), PLASTIC.of("c8a888"), bevel=.004)
        k.box((.14, .010, .10), (-.08, .018, .04), PLASTIC.of("b09070"), bevel=.004, fine=2)
        k.lathe([(.034, 0), (.040, .075), (.036, .075), (.030, .006), (0, .006)], (.11, .014, -.05), PAPER, sides=14, fine=2)
        k.soft((.11, .045, .075), (-.08, .045, .04), FABRIC.of("c89858"), puff=.3, round_=.5, n=4, fine=2)
    k.pop()
