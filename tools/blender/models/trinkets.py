"""Small things people carry, sell and steal. trinket() lays one down among others; each is also a model of its own in assets/items/."""
import math

from kit import (BAG, CARD, CAST, CERAMIC, CHROME, FABRIC, FLESH, GLASS, GRIP, KNIT, LEATHER, PAINT, PAPER, PLASTIC, RAW, RUBBER, STEEL, WOOD, Mat, glow)
from . import model
from . import goods

GOLD = Mat("chrome", "d8a93a")
SILVER = Mat("chrome", "d9dbdd")


def phone(k, n, crack=False, lit=True):
    """Lying on its back, the top toward -z."""
    case = ["161719", "2f5d62", "a63c3a", "d9d6cc", "3a2a55"][n % 5]
    k.cut(k.rounded(.074, .152, .011), .008, (0, .0045, 0), PLASTIC.of(case), (-90, 0, 0), .0012)
    k.cut(k.rounded(.070, .148, .009, 3), .0008, (0, .0088, 0), glow("ffffff", .9) if lit else Mat("chrome", "0a0b0d"), (-90, 0, 0), name=["phone_home", "phone_map", "phone_lock"][n % 3] if lit else None)
    for i in range(2):
        k.cyl(.0055, .002, (-.022, -.0004, -.060 + i * .016), Mat("chrome", "101216"), sides=12, bevel=0, fine=1)
    k.box((.0014, .001, .014), (.0378, .0045, -.030), STEEL, bevel=0, fine=1)


def watch(k, n):
    m = [SILVER, GOLD, PAINT.of("1b1c1e")][n % 3]
    band = [LEATHER.of("3a2012"), m, RUBBER.of("1d1d1e")][n % 3]
    for s in (-1, 1):
        k.tube([(0, .006, s * .020), (0, .007, s * .045), (0, .004, s * .080), (0, .003, s * .105)], [.0095, .009, .008, .007], band, 8, flat=.28)
        if band is m:
            for i in range(8):
                k.box((.017, .0015, .001), (0, .0098 - i * .0006, s * (.030 + i * .010)), PAINT.of("111111"), bevel=0, fine=1)
    k.lathe([(0, 0), (.019, 0), (.020, .002), (.020, .008), (.0185, .0102), (.0168, .0104), (.0165, .0092), (0, .0092)], (0, 0, 0), m, sides=26, edges=(3,), least=8)
    k.lathe([(.0163, .0094), (0, .0094)], (0, 0, 0), PAPER.of(["f4f1e8", "10141b", "123b50"][n % 3], wear=0), sides=22, least=8)
    k.box((.0016, .0006, .010), (.0025, .0099, -.0040), m, (0, -28, 0), bevel=0, fine=1)
    k.box((.0012, .0006, .014), (-.0045, .0100, -.0030), m, (0, 55, 0), bevel=0, fine=1)
    for i in range(12):
        a = math.radians(i * 30)
        k.box((.0010, .0005, .0026), (math.sin(a) * .0138, .0097, math.cos(a) * .0138), m, (0, i * 30, 0), bevel=0, fine=1)
    k.cyl(.0024, .004, (.022, .005, 0), m, (0, 0, 90), sides=10, fine=1)


def ring(k, n):
    m = [GOLD, SILVER][n % 2]
    k.soft((.05, .022, .05), (0, .011, 0), FABRIC.of(["1f2a44", "3a0f14"][n % 2]), puff=.2, round_=.3, n=4)
    k.tube(k.arc(.0095, 0, 360, 18, "xy", (0, .026, 0))[:-1], .0013, m, 6, close=True)
    k.lathe([(0, -.004), (.0042, .0008), (.0030, .0026), (0, .0026)], (0, .0385, 0), Mat("chrome", ["eaf4f8", "2d7f4a", "a5161b", "2d5fc0"][n % 4]), sides=8, angle=10, least=6)


def necklace(k, n):
    m = [GOLD, SILVER][n % 2]
    k.cut([(-.06, 0), (.06, 0), (.05, .09), (.02, .14), (-.02, .14), (-.05, .09)], .012, (0, .035, -.01), FABRIC.of("24262a"), (-62, 0, 0), .002)
    pts = [(math.sin(t) * .036, .045 + math.cos(t) * -.012, .006 + -math.cos(t) * .040) for t in [math.pi * 2 * i / 22 for i in range(22)]]
    k.tube(pts, .0016, m, 5, close=True)
    k.ball(.0055, (0, .034, .050), Mat("chrome", ["2d5fc0", "eaf4f8", "a5161b"][n % 3]), 10)


def coin(k, n):
    k.cut(k.rounded(.05, .05, .004), .003, (0, .0015, 0), PAPER.of("1f2a44"), (-90, 0, 0))
    k.lathe([(0, .003), (.018, .003), (.0185, .0045), (.018, .006), (.0165, .006), (.016, .0052), (0, .0052)], (0, 0, 0), [GOLD, SILVER][n % 2], sides=26, edges=(1, 2, 3), least=8)
    k.lathe([(.007, .0052), (.005, .0062), (0, .0064)], (0, 0, 0), [GOLD, SILVER][n % 2], sides=6, fine=1)


def camera(k, n):
    body = PLASTIC.of("1b1c1e") if n % 2 == 0 else LEATHER.of("2a1c14")
    top = PLASTIC.of("26282b") if n % 2 == 0 else STEEL
    k.box((.132, .062, .042), (0, .033, 0), body, bevel=.005)
    k.box((.130, .020, .040), (0, .073, 0), top, bevel=.004)
    k.box((.044, .024, .040), (0, .090, 0), top, bevel=.007, taper=(.25, .2))
    k.lathe([(0, 0), (.029, 0), (.031, .003), (.031, .020), (.029, .022), (.029, .026), (.033, .028), (.033, .052), (.031, .055), (.027, .055), (.024, .046), (0, .044)], (0, .046, .018), PLASTIC.of("161719"), (90, 0, 0), sides=26, edges=(1, 6, 7), least=8)
    k.lathe([(.024, .047), (.014, .051), (0, .052)], (0, .046, .018), Mat("chrome", "2a3a5a"), (90, 0, 0), sides=18, least=8)
    for i in range(24):
        k.push((0, .046, .058), (0, 0, i * 15))
        k.box((.0018, .003, .014), (0, .0332, 0), PLASTIC.of("050505"), bevel=0, fine=1)
        k.pop()
    k.cyl(.009, .008, (.045, .087, 0), top, sides=16, bevel=.001, fine=2)
    k.cyl(.008, .006, (-.045, .086, 0), STEEL, sides=16, bevel=.001, fine=2)
    k.tube([(-.066, .075, 0), (-.085, .04, .02), (-.075, .004, .055), (0, .003, .09), (.075, .004, .055), (.085, .04, .02), (.066, .075, 0)], .005, LEATHER.of("1d1d1e"), 6, flat=.3, fine=2)


def knife(k, n):
    """Open, lying on its side, the point toward -x."""
    long = [.085, .10, .13][n % 3]
    k.cut([(0, -.009), (0, .010), (-long * .62, .012), (-long, -.004), (-long * .7, -.0095)], .0026, (0, .0065, 0), STEEL, (-90, 0, 0), .0011)
    k.cut([(.0, -.011), (.0, .011), (.045, .013), (.105, .010), (.112, .002), (.108, -.010), (.07, -.007), (.035, -.012)], .012, (0, .0065, 0), [WOOD.of("5a2c16"), GRIP, PLASTIC.of("e8dcc0")][n % 3], (-90, 0, 0), .003)
    for x in (.012, .055, .095):
        k.cyl(.0022, .0128, (x, .0065, 0), STEEL, sides=8, bevel=0, fine=1)


def lighter(k, n):
    m = [SILVER, GOLD, PAINT.of("8e2f2a")][n % 3]
    k.box((.037, .036, .012), (0, .018, 0), m, bevel=.0025)
    k.box((.037, .019, .012), (0, .0462, 0), m, bevel=.0025)
    k.box((.004, .008, .013), (.0186, .037, 0), STEEL, bevel=.001, fine=1)


def binoculars(k, n):
    m = RUBBER.of("26302a" if n % 2 else "1d1d1e")
    for s in (-1, 1):
        k.lathe([(0, 0), (.027, 0), (.029, .004), (.029, .030), (.024, .050), (.021, .085), (.020, .110), (.018, .112), (.018, .128), (.013, .130), (0, .127)], (s * .034, .030, .065), m, (-90, 0, 0), sides=18, edges=(1, 6))
        k.cyl(.0245, .003, (s * .034, .030, .0655), Mat("chrome", "3a2a5a"), (90, 0, 0), sides=16, bevel=0)
    k.box((.024, .014, .05), (0, .032, .01), m, bevel=.003)
    k.cyl(.009, .024, (0, .044, .0), PLASTIC, (90, 0, 0), sides=14, fine=1)


TRINKETS = {"phone": (phone, .10), "watch": (watch, .06), "ring": (ring, .055), "necklace": (necklace, .13), "coin": (coin, .055), "camera": (camera, .16), "knife": (knife, .24), "lighter": (lighter, .04), "binoculars": (binoculars, .14)}


def trinket(k, kind, at, turn=None):
    fn, w = TRINKETS[kind]
    x = at[0] + w / 2 + (.04 if kind == "knife" else 0)
    n = k.r.randrange(12)
    if k.lod < 2:
        with k.push((x, at[1], at[2]), (0, k.r.uniform(-14, 14) if turn is None else turn, 0)):
            fn(k, n)
    return w


def register(k, n):
    r = k.r
    if n == 0:                                        # gray electronic till
        c = PLASTIC.of("b9b5a8")
        k.box((.41, .10, .42), (0, .05, 0), c, bevel=.006)
        k.box((.36, .004, .002), (0, .050, .211), PLASTIC.of("3a3a38"), bevel=0, fine=1)
        k.cyl(.007, .006, (.0, .055, .212), STEEL, (90, 0, 0), sides=12, fine=1)
        k.cut([(-.20, 0), (.20, 0), (.20, .035), (-.04, .125), (-.20, .125)], .39, (0, .10, 0), c, (0, 90, 0), .006)
        k.push((0, .170, .072), (-69.5, 0, 0))
        for i in range(6):
            for j in range(4):
                col = "e8e4d8" if i < 4 else ["a5161b", "2f8a4a", "e0a030", "174a8c"][j]
                k.box((.034, .026, .010), (-.115 + i * .046, -.060 + j * .036, .006), PLASTIC.of(col), bevel=.003, fine=2)
        k.pop()
        k.box((.15, .06, .02), (-.08, .255, -.07), c, (-20, 0, 0), bevel=.004)
        k.pane(.13, .045, (-.08, .256, -.0588), "register", (-20, 0, 0), shine=1.2)
        k.tube([(.10, .22, -.10), (.10, .33, -.10)], .008, PLASTIC.of("3a3a38"), 8)
        k.box((.17, .055, .03), (.10, .355, -.10), c, bevel=.005)
        k.pane(.14, .04, (.10, .355, -.1152), "register", (0, 180, 0), shine=1.2, fine=2)
        k.box((.075, .03, .10), (.135, .232, -.11), PLASTIC.of("3a3a38"), bevel=.004, fine=2)
        k.pane(.055, .11, (.135, .285, -.092), "receipt", (-24, 0, 0), crop=(0, .5, 1, 1), both=True, fine=1)
    elif n == 1:                                      # a touch screen on a stand, drawer below
        d = PLASTIC.of("1d1e20")
        k.box((.40, .09, .40), (0, .045, 0), d, bevel=.005)
        k.cyl(.10, .012, (0, .097, -.02), STEEL, sides=24)
        k.box((.05, .16, .02), (0, .17, -.05), STEEL, (14, 0, 0), bevel=.004)
        k.push((0, .275, .0), (-22, 0, 0))
        k.box((.33, .225, .018), (0, 0, 0), d, bevel=.005)
        k.pane(.30, .20, (0, 0, .0097), "register_touch", shine=.9, gloss=1)
        k.pop()
        k.box((.075, .035, .15), (.26, .02, .08), d, bevel=.006)
        k.pane(.05, .04, (.26, .039, .06), "meter_lcd", (-90, 0, 0), shine=.5, fine=2)
        for i in range(9):
            k.box((.012, .004, .010), (.246 + (i % 3) * .015, .039, .100 + (i // 3) * .014), PLASTIC.of("d9d6cc"), bevel=.001, fine=1)
    elif n == 2:                                      # old brass one
        br = Mat("chrome", "b8893a", wear=.5)
        k.box((.44, .11, .42), (0, .055, 0), WOOD.of("4a2814"), bevel=.006)
        k.box((.40, .075, .008), (0, .055, .212), br, bevel=.003)
        k.lathe([(.012, 0), (.007, .010), (.013, .018), (0, .022)], (0, .055, .216), br, (90, 0, 0), sides=12, fine=2)
        k.cut([(.19, 0), (.19, .06), (.10, .22), (-.02, .30), (-.19, .30), (-.19, 0)], .40, (0, .11, 0), br, (0, -90, 0), .008)
        for i in range(7):
            for j in range(3):
                p = (-.135 + i * .045, .185 + j * .048, .205 - j * .030)
                k.tube([(p[0], p[1] - .02, p[2] - .05), p], .003, STEEL, 5, fine=1)
                k.lathe([(0, 0), (.011, 0), (.011, .004), (.009, .006), (0, .006)], p, CERAMIC, (62, 0, 0), sides=12, fine=1)
        k.box((.38, .10, .03), (0, .46, -.10), br, bevel=.012)
        k.pane(.33, .065, (0, .46, -.0845), "register", shine=.0, gloss=.8, crop=(.0, .3, 1, 1))
        k.tube([(.215, .20, .0), (.245, .20, .0), (.245, .30, .10), (.275, .30, .10)], .007, STEEL, 8)
        k.ball(.014, (.285, .30, .10), PLASTIC, 10)
    else:                                             # the drawer hangs out, emptied
        register(k, 0)
        cash_tray(k, (0, .012, .36), r, 2)


def cash_tray(k, at, r, coins=6):
    d = PLASTIC.of("2a2b2e")
    with k.push(at):
        k.box((.38, .012, .34), (0, .006, 0), d, bevel=.002)
        for x, z, w, dd in ((0, .165, .38, .012), (0, -.165, .38, .012), (-.185, 0, .012, .34), (.185, 0, .012, .34), (0, .055, .37, .006)):
            k.box((w, .078, dd), (x, .045, z), d, bevel=.002)
        for i in range(4):
            k.box((.005, .07, .22), (-.111 + i * .074, .042, -.055), d, bevel=.001, fine=2)
        for i in range(5):
            k.box((.005, .05, .10), (-.12 + i * .061, .035, .11), d, bevel=.001, fine=2)
        for i in range(5):
            x = -.148 + i * .074
            many = r.randrange(0, 5) if coins > 3 else (1 if i == 1 else 0)
            for q in range(many * 2):
                money(k, (x, .014 + q * .0022, -.055), "bill_1" if i < 2 else "bill_20" if i < 4 else "bill_100", 90 + r.uniform(-3, 3))
            if many:
                k.box((.03, .006, .10), (x, .022 + many * .005, -.07), STEEL, (-5, 0, 0), bevel=.001, fine=1)
        for i in range(6):
            for _q in range(coins):
                k.cyl(r.uniform(.009, .013), .0018, (-.153 + i * .061 + r.uniform(-.014, .014), .014 + r.uniform(0, .012), .11 + r.uniform(-.03, .03)), STEEL.of("b87a3c" if i < 2 else "c9cccf"), (r.uniform(-25, 25), 0, r.uniform(-25, 25)), sides=10, bevel=0, fine=1)


def money(k, at, bill="bill_20", turn=0.0, curl=.0015):
    o = k.r.uniform(0, 6)
    k.sheet(.156, .066, lambda a, b: curl * math.sin(a * 3 + o) + curl, at, PAPER.of((1, 1, 1), wear=.05), (0, turn, 0), 4 if k.lod == 0 else 1, 1, name=bill)


def cash_band(k, at, bill="bill_100", turn=0.0, thick=.011):
    with k.push(at, (0, turn, 0)):
        k.box((.156, thick, .066), (0, thick / 2, 0), PAPER.of("cfd3b8", wear=.1), bevel=.0006, prints={"t": bill, "b": bill})
        k.box((.032, thick + .0014, .0675), (0, thick / 2, 0), PAPER.of({"bill_100": "c9a04a", "bill_20": "7a5aa0"}.get(bill, "2d5fc0")), bevel=.0003)


# ------------------------------------------------------------------------------------------- the same things by themselves
def _alone(name, fn, count):
    @model("items", name, count)
    def one(k, n):
        fn(k, n)


_alone("phone", phone, 5)
_alone("watch", watch, 3)
_alone("ring_box", ring, 4)
_alone("necklace", necklace, 3)
_alone("coin", coin, 2)
_alone("camera", camera, 2)
_alone("knife", knife, 3)
_alone("lighter", lighter, 3)
_alone("binoculars", binoculars, 2)


@model("items", "book", 24)
def book(k, n):
    goods.bookish(k, n * 4 + n % 3, (0, .0, 0), turn=(-90, 0, 90) if False else (0, 0, 0), front=True)


@model("items", "record", 10)
def record_(k, n):
    goods.record(k, n * 2, (0, 0, 0))
    k.push((.10, .1575, -.004), (90, 0, 0))
    k.lathe([(0, 0), (.15, 0), (.1505, .001), (.15, .002), (.052, .002), (.052, .0024), (0, .0024)], (0, 0, 0), Mat("plastic", "0c0c0d"), sides=32, least=10)
    k.pop()


@model("items", "wallet", 3)
def wallet(k, n):
    m = [LEATHER.of("4a2814"), LEATHER.of("1d1d1e"), FABRIC.of("26364a")][n]
    k.soft((.112, .016, .092), (0, .008, 0), m, puff=.12, round_=.35, n=6)
    k.box((.108, .0006, .001), (0, .008, .047), PAPER.of("e6dcc2"), bevel=0, fine=1)
    k.box((.086, .0012, .054), (.006, .0165, -.012), PAPER.of((1, 1, 1), wear=.7), (0, 4, 1), bevel=0, prints={"t": ["card_cedar", "id_license", "card_north"][n]}, fine=2)
    money(k, (0, .013, -.040), "bill_20")


@model("items", "keys", 3)
def keys(k, n):
    k.tube(k.arc(.013, 0, 360, 16, "xz", (0, .003, 0))[:-1], .0012, STEEL, 6, close=True)
    for i, a in enumerate((10, 48, 95, 150)[:3 + n % 2]):
        k.push((0, .002 + i * .0018, 0), (0, a, 0))
        m = [STEEL, STEEL.of("c8a04c"), STEEL][i % 3]
        k.cut([(.013 + .012 + .012 * math.cos(t), .012 * math.sin(t)) for t in [math.radians(20 * q + 10) for q in range(1, 18)]], .002, (0, 0, 0), m, (-90, 0, 0), .0004)
        k.cut([(.034, -.004), (.034, .004), (.064, .004), (.068, .001), (.064, -.002), (.060, -.004), (.056, -.0015), (.052, -.004), (.047, -.002), (.042, -.004)], .002, (0, 0, 0), m, (-90, 0, 0), .0004)
        k.pop()
    k.push((0, .004, 0), (0, 230, 0))
    if n == 0:
        k.soft((.060, .014, .034), (.047, .004, 0), PLASTIC.of("161719"), puff=.25, round_=.45, n=6)
        for q in range(3):
            k.cyl(.005, .003, (.032 + q * .014, .0118, 0), PLASTIC.of("4a4c50"), sides=10, fine=1)
    elif n == 1:
        k.box((.05, .003, .028), (.043, .002, 0), PLASTIC.of("a5161b"), bevel=.001)
    else:
        goods_tag = Mat("fabric", "2f5d62")
        k.tube([(.013, 0, 0), (.05, .002, .004), (.10, .001, -.006), (.13, 0, 0)], .008, goods_tag, 6, flat=.15)
    k.pop()


@model("items", "cash", 5)
def cash(k, n):
    r = k.r
    if n == 0:
        for i in range(7):
            money(k, (r.uniform(-.05, .05), .001 + i * .002, r.uniform(-.04, .04)), r.choice(["bill_1", "bill_20"]), r.uniform(0, 360), .004)
    elif n == 1:
        cash_band(k, (0, 0, 0))
    elif n == 2:
        for i in range(6):
            cash_band(k, (r.uniform(-.004, .004) + (i % 2) * .165 - .08, (i // 2) * .0115, r.uniform(-.004, .004)), "bill_100" if i else "bill_20", r.uniform(-4, 4))
    elif n == 3:
        for i in range(40):
            cash_band(k, ((i % 2) * .160 - .08, (i // 8) * .0115 * 2, (i // 2 % 4) * .070 - .105), "bill_100", r.uniform(-1.5, 1.5), .0225)
        k.box((.33, .11, .02), (0, .055, 0), PLASTIC.of("d9dfe0"), bevel=0, fine=2)
    else:
        for i in range(12):
            k.cyl(r.uniform(.009, .013), .0018, (r.uniform(-.05, .05), .001 + r.random() * .003, r.uniform(-.05, .05)), STEEL.of(r.choice(["b87a3c", "c9cccf"])), (r.uniform(-6, 6), 0, r.uniform(-6, 6)), sides=14, bevel=.0003)


@model("items", "cash_tray", 1)
def cash_tray_(k, n):
    cash_tray(k, (0, 0, 0), k.r)


def _goods():
    for name, fn in (("box_product", goods.BOXES), ("can", list(goods.CANS)), ("bottle", list(goods.BOTTLE)), ("bag_product", list(goods.BAGS)), ("jug", list(goods.JUGS))):
        def one(k, n, name=name, fn=fn):
            {"box_product": goods.carton, "can": goods.can, "bottle": goods.bottle, "bag_product": goods.pouch, "jug": goods.jug}[name](k, fn[n], (0, 0, 0), 0.0)
        model("items", name, len(fn))(one)
    model("items", "smokes_pack", 5)(lambda k, n: goods.smokes(k, n, (0, 0, 0), 0.0, True))


_goods()
