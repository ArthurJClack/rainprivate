"""Things to eat and what they come on."""
import math

from kit import (CARD, CERAMIC, CHROME, CRUST, FLESH, FOAM, GLASS, LEAF, PAINT, PAPER, PLASTIC, RAW, STEEL, WOOD, Mat, glow)
from . import model

CHOC = Mat("plastic", "3a1a0c")


def pastry(k, kind, at, r):
    x, y, z = at
    if k.lod == 2:
        k.ball(.038, (x, y + .018, z), CRUST.of("c98a48"), 8, squash=(1, .5, 1))
        return
    with k.push(at, (0, r.uniform(0, 360), 0)):
        if kind in (0, 1, 2):                         # donuts
            ice = [None, "e6398b", "3a1a0c", "f1ead9"][r.randrange(4)]
            pr = [(.016 + .022 + .022 * math.cos(math.radians(a)), .018 + .018 * math.sin(math.radians(a))) for a in range(-180, 181, 45)]
            k.lathe(pr, (0, 0, 0), CRUST.of("c98a48"), sides=14, angle=80)
            if ice:
                pr = [(.038 + .0232 * math.cos(math.radians(a)), .019 + .0195 * math.sin(math.radians(a))) for a in range(10, 181, 34)]
                k.lathe(pr, (0, 0, 0), Mat("chrome", ice, wear=0) if ice == "x" else Mat("ceramic", ice), sides=14, angle=80)
                for _i in range(12):
                    a, q = r.uniform(0, 6.28), r.uniform(.030, .048)
                    k.box((.006, .002, .002), (math.cos(a) * q, .0375, math.sin(a) * q), PLASTIC.of(r.choice(["e0a030", "2d7fc0", "f1f0ea", "2f8a4a"])), (0, r.uniform(0, 180), 0), bevel=0, fine=1)
        elif kind == 3:                               # croissant
            pts = [(math.sin(t) * .045, .016, math.cos(t) * .040 - .02) for t in [math.radians(a) for a in range(-110, 111, 22)]]
            k.tube(pts, [.006, .011, .016, .019, .021, .022, .021, .019, .016, .011, .006], CRUST.of("b8742c"), 9)
        elif kind == 4:                               # muffin
            k.lathe([(0, 0), (.022, 0), (.030, .036), (.039, .042), (.036, .058), (.020, .070), (0, .073)], (0, 0, 0), CRUST.of("a8682c"), sides=14, angle=60)
            k.lathe([(.0225, .001), (.0305, .036)], (0, 0, 0), PAPER.of("e6dcc2"), sides=22, angle=5, fine=2)
        elif kind == 5:                               # cake with a slice out
            c = r.choice(["f1ead9", "3a1a0c", "e8a0b0", "efe3b0"])
            k.lathe([(0, 0), (.105, 0), (.108, .004), (.108, .085), (.102, .090), (0, .090)], (0, .006, 0), Mat("ceramic", c), sides=28, arc=315, angle=40)
            for a in (0, 315):
                k.push((0, .006, 0), (0, a, 0))
                k.box((.001, .080, .10), (0, .043, .052), CRUST.of("d8a860"), bevel=0)
                k.box((.0014, .010, .10), (0, .045, .052), Mat("flesh", "a5161b"), bevel=0)
                k.pop()
            for i in range(7):
                a = math.radians(20 + i * 42)
                k.ball(.009, (math.sin(a) * .085, .102, math.cos(a) * .085), Mat("chrome", "a5161b"), 10)
                k.lathe([(.014, 0), (.010, .008), (0, .010)], (math.sin(a) * .085, .094, math.cos(a) * .085), Mat("ceramic", c), sides=8)
            k.cyl(.125, .006, (0, .003, 0), CARD.of("d8a93a"), sides=28)
        else:                                         # loaf cake
            k.soft((.13, .065, .065), (0, .032, 0), CRUST.of("a8682c"), puff=.35, round_=.4, n=6)
            k.tube([(-.055, .066, 0), (0, .070, .004), (.055, .066, 0)], .004, CRUST.of("e0b070"), 5, fine=1)


@model("items", "food", 14)
def food(k, n):
    r = k.r
    plate = n in (0, 2, 6, 7, 8, 9)
    if plate:
        k.lathe([(0, .004), (.055, .004), (.06, 0), (.066, .004), (.115, .016), (.117, .019), (.11, .018), (.066, .008), (0, .008)], (0, 0, 0), CERAMIC, sides=32, least=10)
        k.push((0, .009, 0))
    if n in (0, 1):                                   # burger, with fries on the plate
        if n == 1:
            k.sheet(.20, .20, lambda a, b: .004 + .012 * max(abs(a), abs(b)) ** 4 + .003 * math.sin(a * 9 + b * 7), (0, 0, 0), PAPER.of("f1e6c8"), nx=10, nz=10)
        k.push((-.03 if n == 0 else 0, .003, 0))
        k.lathe([(0, 0), (.046, 0), (.052, .006), (.050, .016), (0, .016)], (0, 0, 0), CRUST.of("d9a050"), sides=20)
        k.lathe([(0, .016), (.053, .017), (.055, .024), (.052, .032), (0, .032)], (0, 0, 0), Mat("crust", "4a2412"), sides=18)
        k.box((.088, .003, .088), (0, .034, 0), Mat("flesh", "f0a81c"), (0, 20, 0), bevel=.001)
        k.sheet(.115, .115, lambda a, b: .004 * math.sin(a * 11) * math.cos(b * 9), (0, .039, 0), LEAF.of("6fae3c"), nx=10, nz=10, fine=2)
        k.lathe([(0, .042), (.044, .042), (.044, .048), (0, .048)], (0, 0, 0), Mat("flesh", "c23b22"), sides=16)
        k.lathe([(0, .048), (.049, .048), (.053, .056), (.050, .070), (.036, .083), (.016, .089), (0, .090)], (0, 0, 0), CRUST.of("c98238"), sides=20, angle=70)
        for _i in range(26):
            a, q = r.uniform(0, 6.28), .036 * math.sqrt(r.random())
            k.ball(.0022, (math.cos(a) * q, .0895 - q * q * 5.5, math.sin(a) * q), PAPER.of("f1ead9"), 5, fine=1, squash=(1, .6, 1.5))
        k.pop()
        if n == 0:
            for _i in range(18 if k.lod == 0 else 8):
                k.box((.007, .007, r.uniform(.045, .075)), (.058 + r.uniform(-.018, .018), .006 + r.uniform(0, .022), r.uniform(-.03, .03)), CRUST.of("f0c868"), (r.uniform(-20, 20), r.uniform(0, 180), 0), bevel=.001)
    elif n in (2, 3):                                 # pizza: a slice, a pie in its box
        if n == 3:
            k.box((.36, .003, .36), (0, .0015, 0), CARD, bevel=0)
            for s in (-1, 1):
                k.box((.36, .042, .003), (0, .021, s * .18), CARD, bevel=0)
                k.box((.003, .042, .36), (s * .18, .021, 0), CARD, bevel=0)
            k.push((0, .042, -.18), (-108, 0, 0))
            k.box((.36, .003, .36), (0, .0, .18), CARD, bevel=0, prints={"t": "pizza_lid", "b": ("pizza_lid", (0, 0, .05, .05))})
            k.pop()
        m = PAPER.of((1, 1, 1), wear=.25)
        cut = 45 if n == 2 else 360 - 45
        seg = 5 if n == 2 else 28
        v, f, uv = [(0, .010, 0)], [], []
        for i in range(seg + 1):
            t = math.radians(cut * i / seg)
            v.append((math.sin(t) * .148, .010, math.cos(t) * .148))
        for i in range(seg):
            f.append((0, i + 1, i + 2))
            uv.append([(.5, .5)] + [(.5 + .48 * math.sin(math.radians(cut * q / seg)), .5 - .48 * math.cos(math.radians(cut * q / seg))) for q in (i, i + 1)])
        off = (0, .004, -.09) if n == 2 else (0, .001, 0)
        k.add(v, f, m, uv, prints=["food_pizza"] * len(f), at=off)
        k.tube([(math.sin(math.radians(cut * i / seg)) * .150, .010, math.cos(math.radians(cut * i / seg)) * .150) for i in range(seg + 1)], .011, CRUST.of("c98a48"), 8, at=off)
        k.lathe([(0, 0), (.148, 0), (.150, .009)], off, CRUST.of("d9a860"), sides=28, arc=cut)
    elif n == 4:                                      # hot dog
        k.tube([(-.075, .016, .010), (.075, .016, .010)], .017, CRUST.of("d9a050"), 10)
        k.tube([(-.075, .016, -.010), (.075, .016, -.010)], .017, CRUST.of("d9a050"), 10)
        k.tube([(-.088, .026, 0), (-.08, .028, 0), (.08, .028, 0), (.088, .026, 0)], [.006, .013, .013, .006], Mat("flesh", "9a3a1c"), 10)
        k.tube([(-.07 + i * .010, .0415, .005 * (1 if i % 2 else -1)) for i in range(15)], .003, Mat("chrome", "e8b010"), 6, fine=2)
    elif n == 5:                                      # donuts in a box
        k.box((.25, .003, .18), (0, .0015, 0), CARD.of("e6a0b0"), bevel=0)
        for s in (-1, 1):
            k.box((.25, .05, .003), (0, .025, s * .09), CARD.of("e6a0b0"), bevel=0)
            k.box((.003, .05, .18), (s * .125, .025, 0), CARD.of("e6a0b0"), bevel=0)
        for i in range(6):
            pastry(k, i % 3, (-.08 + (i % 3) * .08, .004, -.042 + (i // 3) * .084), r)
    elif n == 6:                                      # taco x2
        for z in (-.032, .032):
            k.cut([(-.062, 0)] + [(.062 * math.cos(math.radians(a)), .062 * math.sin(math.radians(a))) for a in range(180, -1, -15)][1:], .0025, (0, .002, z - .012), CRUST.of("e8b858"), (-14, 0, 0))
            k.cut([(-.062, 0)] + [(.062 * math.cos(math.radians(a)), .062 * math.sin(math.radians(a))) for a in range(180, -1, -15)][1:], .0025, (0, .002, z + .012), CRUST.of("e8b858"), (14, 0, 0))
            for _i in range(16):
                k.box((.016, .006, .008), (r.uniform(-.045, .045), .046 + r.uniform(-.012, .010), z + r.uniform(-.012, .012)), Mat("flesh", r.choice(["6fae3c", "c23b22", "f0d070", "8a4a24"])), (r.uniform(0, 90), r.uniform(0, 90), 0), bevel=.001, fine=2)
    elif n == 7:                                      # eggs and bacon
        for s in (-1, 1):
            k.sheet(.085, .080, lambda a, b: (a * .0425 * (1 + .1 * math.sin(b * 6)), .003 * max(0, 1 - a * a - b * b), b * .040), (s * .035, .001, -.02), Mat("ceramic", "f4f1e8"), nx=8, nz=8)
            k.ball(.015, (s * .035, .003, -.02), Mat("chrome", "f0a010"), 14, squash=(1, .6, 1))
        for i in range(3):
            k.sheet(.11, .024, lambda a, b: .005 + .004 * math.sin(a * 9 + i), (0, .001, .030 + i * .022), Mat("flesh", "8e2f1c"), nx=14, nz=1)
    elif n == 8:                                      # noodles would be a bowl; here: steak
        k.soft((.115, .024, .082), (-.015, .012, 0), Mat("crust", "5a2814"), puff=.3, round_=.4, n=8, rough=.003)
        k.soft((.035, .012, .035), (-.015, .030, 0), Mat("chrome", "f2d878"), puff=.2, round_=.3, n=4)
        for i in range(5):
            k.tube([(.055, .004, -.05 + i * .016), (.082, .010, -.045 + i * .018)], .004, LEAF.of("4d8a3a"), 6)
            k.ball(.008, (.086, .012, -.044 + i * .018), LEAF.of("2f6a2a"), 8)
    elif n == 9:                                      # sushi
        for i in range(6):
            p = (-.055 + (i % 3) * .05, 0, -.03 + (i // 3) * .055)
            k.soft((.022, .018, .046), (p[0], .009, p[2]), Mat("foam", "f4f2ea"), puff=.2, round_=.4, n=5)
            k.soft((.024, .008, .056), (p[0], .021, p[2]), Mat("flesh", ["f07838", "c23b22", "f4c0a0"][i % 3]), puff=.2, round_=.4, n=5)
    elif n in (10, 11):                               # chowder in bread, noodles in a bowl
        if n == 10:
            k.lathe([(0, 0), (.05, 0), (.072, .025), (.075, .050), (.062, .068), (.052, .066), (.050, .056), (0, .056)], (0, 0, 0), CRUST.of("b8783a"), sides=24, angle=70)
            k.lathe([(.0515, .058), (0, .059)], (0, 0, 0), Mat("ceramic", "efe3c4"), sides=20)
        else:
            k.lathe([(0, 0), (.035, 0), (.036, .010), (.070, .040), (.088, .078), (.085, .079), (.080, .068), (0, .066)], (0, 0, 0), Mat("ceramic", "a5161b"), sides=28)
            k.lathe([(.080, .067), (0, .068)], (0, 0, 0), Mat("chrome", "a8682c"), sides=22)
            for i in range(14):
                a = r.uniform(0, 6.28)
                k.tube([(math.cos(a + q * .5) * (.02 + .008 * q % .05), .068 + .004 * math.sin(q * 1.7 + i), math.sin(a + q * .5) * (.055 - .006 * q)) for q in range(7)], .0022, Mat("flesh", "f0dc9a"), 5, fine=1)
            k.tube([(-.10, .085, .03), (.12, .092, -.02)], .003, WOOD.of("5a2c16"), 6)
            k.tube([(-.10, .085, .04), (.12, .092, -.005)], .003, WOOD.of("5a2c16"), 6)
        for _i in range(12):
            a, q = r.uniform(0, 6.28), .045 * math.sqrt(r.random())
            y = .060 if n == 10 else .070
            k.box((.010, .006, .010), (math.cos(a) * q, y, math.sin(a) * q), Mat("flesh", r.choice(["f0a850", "4d8a3a", "f4e6c8"])), (0, r.uniform(0, 90), 0), bevel=.002, fine=1)
    elif n == 12:                                     # fruit
        for i, (x, z, c) in enumerate(((-.05, .0, "b3261e"), (.035, .035, "6fae3c"), (.03, -.045, "e8771c"))):
            k.lathe([(0, .006), (.018, .001), (.034, .016), (.039, .038), (.032, .062), (.014, .068), (0, .060)], (x, 0, z), Mat("ceramic" if i < 2 else "leather", c), sides=20, angle=80)
            k.tube([(x, .060, z), (x + .003, .078, z)], .0015, RAW.of("5a4028"), 5, fine=1)
        pts = [(-.02 + math.sin(math.radians(a)) * .085, .020, .05 + math.cos(math.radians(a)) * .06) for a in range(-55, 56, 11)]
        k.tube(pts, [.004, .012, .016, .018, .019, .019, .019, .018, .016, .010, .004], Mat("leaf", "f0cc30"), 6)
    else:                                             # loaf of bread, two slices off
        k.soft((.20, .11, .10), (0, .055, 0), CRUST.of("b8743a"), puff=.25, round_=.30, n=8)
        for i in range(2):
            k.soft((.014, .105, .095), (.125 + i * .03, .012 + i * .004, .0), Mat("foam", "efdcb0"), (0, 0, 78 + i * 6), puff=.05, round_=.4, n=5)
    if plate:
        k.pop()


@model("items", "cup", 8)
def cup(k, n):
    if n in (0, 1):                                   # paper coffee cup, lidded
        k.lathe([(0, .004), (.028, .004), (.029, 0), (.041, .110)], (0, 0, 0), PAPER.of("f1ead9", wear=.2), sides=24)
        k.lathe([(.0315, .030), (.0385, .086)], (0, 0, 0), CARD.of("8a5a33" if n else "2f4a36"), sides=24)
        k.lathe([(.0425, .108), (.0435, .112), (.0415, .118), (.039, .124), (.036, .122), (0, .120)], (0, 0, 0), PLASTIC.of("f4f4f0" if n else "161719"), sides=24)
        k.pane(.040, .026, (0, .060, .0372), ["coffee_drizzle", "coffee_gray"][n], (-7, 0, 0), crop=(.05, .72, .95, .97), fine=2)
    elif n in (2, 3):                                 # mug
        c = ["2f5d62", "f1ead9"][n - 2]
        k.lathe([(0, 0), (.036, 0), (.040, .004), (.041, .092), (.039, .095), (.036, .092), (.035, .010), (0, .010)], (0, 0, 0), CERAMIC.of(c), sides=26)
        k.lathe([(.0355, .074), (0, .074)], (0, 0, 0), Mat("chrome", "2a140a"), sides=18)
        k.tube([(.040, .078, 0), (.060, .076, 0), (.068, .056, 0), (.062, .034, 0), (.040, .022, 0)], .0055, CERAMIC.of(c), 8, turn=(0, 30, 0))
        if n == 3:
            k.pane(.050, .028, (0, .05, .0412), "sticker_1", fine=2)
    elif n == 4:                                      # soda with a straw
        k.lathe([(0, .004), (.031, .004), (.032, 0), (.044, .135)], (0, 0, 0), PAPER.of("b3261e", wear=.3), sides=24)
        k.lathe([(.046, .133), (.046, .139), (.040, .144), (0, .143)], (0, 0, 0), PLASTIC.of("e8eef0"), sides=24)
        k.tube([(.006, .10, 0), (.010, .19, 0), (.022, .215, 0)], .0035, PLASTIC.of("f1f0ea"), 8)
        k.pane(.055, .05, (0, .072, .0388), "vend_soda", (-5, 0, 0), crop=(0, .68, 1, 1), fine=2)
    elif n == 5:                                      # red party cup
        k.lathe([(0, .003), (.030, .003), (.031, 0), (.037, .06), (.0375, .062), (.045, .118), (.047, .120), (.045, .122), (.036, .06), (.029, .006), (0, .006)], (0, 0, 0), PLASTIC.of("b3161b"), sides=26)
    elif n == 6:                                      # pint of beer
        k.lathe([(0, 0), (.030, 0), (.031, .004), (.044, .150), (.042, .150), (.029, .012), (0, .012)], (0, 0, 0), GLASS, sides=24)
        k.lathe([(0, .013), (.0285, .013), (.0400, .130), (0, .130)], (0, 0, 0), Mat("chrome", "c87a10"), sides=20)
        k.lathe([(.0400, .130), (.0415, .146), (.030, .151), (0, .149)], (0, 0, 0), Mat("foam", "f4ecd8"), sides=20)
    else:                                             # wine glass
        k.lathe([(0, 0), (.034, 0), (.034, .002), (.006, .008), (.0035, .02), (.0035, .085), (.010, .094), (.034, .118), (.041, .145), (.036, .195), (.0350, .195), (.040, .145), (.032, .119), (0, .100)], (0, 0, 0), GLASS, sides=26)
        k.lathe([(0, .100), (.031, .119), (.039, .142), (0, .142)], (0, 0, 0), Mat("chrome", "4a0a18"), sides=22)
