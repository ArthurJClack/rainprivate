"""Books, bottles, cans, boxes: things that stand on shelves by the dozen, and by themselves in assets/items/."""
import math

from kit import (BAG, CARD, CERAMIC, CHROME, CRUST, FABRIC, FLESH, FOAM, GLASS, GRIP, KNIT, LEAF, LEATHER, PAINT, PAPER, PLASTIC, PRINTS, RAW, RUBBER, STEEL, VINYL, WOOD, Mat, glow, lin)

BOOKS = sum(1 for p in PRINTS if p.startswith("book_"))
RECORDS = sum(1 for p in PRINTS if p.startswith("record_"))
BOXES = ["cereal_loops", "cereal_bran", "cereal_moon", "crackers", "mac", "pasta", "tea", "detergent", "bandages", "cold_meds", "painkiller", "condoms", "bulbs", "cake", "dogtreats", "fishsticks",
         "pizza_frozen", "trashbags", "ammo_9", "ammo_12", "ammo_556", "ammo_308", "smokes_carton", "spark", "oilfilter", "screws"]
# w, h, d in m
BOX = {"cereal_loops": (.19, .28, .06), "cereal_bran": (.19, .28, .06), "cereal_moon": (.19, .28, .06), "crackers": (.14, .22, .07), "mac": (.09, .18, .035), "pasta": (.09, .25, .04), "tea": (.13, .10, .08),
       "detergent": (.20, .27, .09), "bandages": (.09, .11, .04), "cold_meds": (.10, .13, .03), "painkiller": (.06, .10, .05), "condoms": (.08, .12, .04), "bulbs": (.12, .13, .12), "cake": (.13, .19, .04),
       "dogtreats": (.16, .22, .07), "fishsticks": (.18, .24, .05), "pizza_frozen": (.28, .28, .035), "trashbags": (.12, .20, .07), "ammo_9": (.11, .06, .065), "ammo_12": (.11, .065, .065), "ammo_556": (.09, .07, .045),
       "ammo_308": (.10, .075, .05), "smokes_carton": (.28, .09, .048), "spark": (.07, .10, .03), "oilfilter": (.09, .10, .09), "screws": (.09, .12, .05)}
FOOD = BOXES[:7] + ["cake", "dogtreats"]
MEDS = ["bandages", "cold_meds", "painkiller", "condoms", "bandages", "cold_meds"]
HARD = ["bulbs", "trashbags", "screws", "spark", "oilfilter", "detergent"]
CANS = {"soda_cola": (.033, .122), "soda_lime": (.033, .122), "soda_orange": (.033, .122), "soda_root": (.033, .122), "energy": (.029, .155), "beer_lager": (.033, .122), "beer_ipa": (.033, .156), "beer_light": (.033, .122),
        "soup_tomato": (.034, .101), "soup_chowder": (.038, .115), "beans": (.038, .112), "tuna": (.043, .038), "spray_red": (.033, .19), "spray_black": (.033, .19), "spray_blue": (.033, .19), "paint_can": (.083, .19),
        "oil_can": (.05, .14), "dog_can": (.038, .11), "corn": (.038, .11), "peaches": (.05, .118)}
SODAS = ["soda_cola", "soda_lime", "soda_orange", "soda_root", "energy"]
BEERS = ["beer_lager", "beer_ipa", "beer_light"]
TINS = ["soup_tomato", "soup_chowder", "beans", "dog_can", "corn", "peaches"]
BAGS = {"chips_salt": (.17, .25, .07), "chips_bbq": (.17, .25, .07), "chips_hot": (.16, .24, .07), "chips_onion": (.17, .25, .07), "pretzels": (.16, .23, .06), "candy_fish": (.11, .16, .03), "coffee_drizzle": (.10, .20, .07),
        "coffee_gray": (.10, .20, .07), "flour": (.13, .21, .10), "sugar": (.12, .18, .09), "rice": (.26, .38, .10), "dogfood": (.36, .56, .14), "cement": (.40, .58, .13), "ice": (.26, .40, .15)}
CHIPS = ["chips_salt", "chips_bbq", "chips_hot", "chips_onion", "pretzels"]
# glass color, radius, height of the shoulder, whole height, radius of the neck, cap color
BOTTLE = {"whiskey_oak": ("6b3510", .042, .17, .27, .013, "2a1a10"), "whiskey_rye": ("7a3c12", .040, .19, .29, .014, "8e2f2a"), "vodka": ("dfe9ec", .037, .21, .31, .013, "2d5873"), "gin": ("9fc7b8", .038, .19, .28, .014, "20302a"),
          "rum": ("3a1a0c", .041, .18, .27, .014, "161616"), "tequila": ("e8e2c8", .043, .15, .25, .013, "a8824a"), "wine_red": ("1c2a18", .037, .19, .30, .0135, "4a1626"), "wine_white": ("8a9a4a", .037, .17, .31, .0135, "c9b26a"),
          "wine_cheap": ("20301c", .037, .19, .30, .0135, "a63c3a"), "champagne": ("16261a", .043, .16, .31, .014, "c8a04c"), "beer_brown": ("4a2208", .031, .13, .23, .0125, "c8a04c"), "beer_green": ("1c5a2a", .031, .13, .23, .0125, "d9dbdd"),
          "forty": ("5a2c0c", .046, .22, .31, .017, "d9dbdd"), "hot_sauce": ("a8240c", .022, .11, .16, .010, "b3261e"), "ketchup": ("a01c10", .031, .13, .20, .014, "f1f0ea")}
SPIRITS = ["whiskey_oak", "whiskey_rye", "vodka", "gin", "rum", "tequila"]
WINES = ["wine_red", "wine_white", "wine_cheap", "champagne"]
JUGS = {"bleach": ("eef2f4", .075, .26), "milk": ("f4f5f2", .075, .25), "wiper": ("4d9ad0", .08, .29), "coolant": ("6fae3c", .08, .29), "water": ("c4dfea", .032, .21)}


def bookish(k, i, at, h=None, thick=None, deep=None, turn=(0, 0, 0), lean=0.0, front=False):
    """Book i standing: its spine toward +z (or its cover, with front), the middle of its foot at `at`. Returns its thickness."""
    r = k.r
    cover, spine = "book_%d" % (i % BOOKS), "spine_%d" % (i % BOOKS)
    h = h or r.uniform(.185, .245)
    d = deep or h * r.uniform(.64, .70)
    t = thick or r.uniform(.018, .042)
    x, y, z = at
    with k.push(at, turn):
        if lean:
            k.push((0, 0, 0), (0, 0, lean))
        if front:
            k.push((0, 0, 0), (0, -90, 0))
        if k.lod == 2:
            k.box((t, h, d), (0, h / 2, 0), PAPER.of(wear=.25), prints={"f": spine, "r": cover, "l": cover})
        else:
            c = .0022
            # Cover boards, a round back, and the pages a little smaller inside.
            w = PAPER.of((1, 1, 1), wear=.35)
            for s, side in ((-1, "l"), (1, "r")):
                k.box((c, h, d), (s * (t / 2 - c / 2), h / 2, 0), w, bevel=0, prints={side: cover, "t": spine, "k": spine, "b": spine, "l" if s > 0 else "r": cover})
            n = 4 if k.lod == 0 else 1
            v, f, uv = [], [], []
            for a in range(n + 1):
                u = a / n
                zz = d / 2 + math.sin(u * math.pi) * min(t * .16, .005)
                for b in (0, 1):
                    v.append(((u - .5) * t, b * h, zz))
            for a in range(n):
                f.append((a * 2, a * 2 + 2, a * 2 + 3, a * 2 + 1))
                uv.append([(a / n, 0), ((a + 1) / n, 0), ((a + 1) / n, 1), (a / n, 1)])
            k.add(v, f, w, uv, prints=[spine] * n, angle=60)
            k.box((t - c * 2, h - .007, d - .004), (0, h / 2, -.001), PAPER.of("e6dcc2"), bevel=0)
        if front:
            k.pop()
        if lean:
            k.pop()
    return t


def book_row(k, x0, x1, y, z, tall=.30, start=None, gaps=.08, mess=.12):
    """A shelf's worth of books from x0 to x1 with their spines at z. Sometimes one leans, lies on top or is turned to show."""
    r, x = k.r, x0
    i = r.randrange(BOOKS) if start is None else start
    top = min(tall - .02, .25)
    while x < x1 - .02:
        if r.random() < gaps * .5:
            x += r.uniform(.03, .12)
            continue
        if r.random() < mess and x < x1 - .30:                          # a pile on its side
            yy = y
            for _n in range(r.randrange(2, 5)):
                h, t = r.uniform(.19, .235), r.uniform(.02, .035)
                if yy + t > y + top:
                    break
                with k.push((x + .125, yy, z - .08), (0, r.uniform(-7, 7), 0)):
                    bookish(k, i, (h / 2, t / 2, 0), h, t, h * .66, turn=(0, 0, 90))
                yy += t
                i += 1
            x += .26
            continue
        run = r.choice((3, 5, 8, 12))
        for _n in range(run):
            h = min(r.uniform(.185, .245), top)
            t = r.uniform(.018, .042)
            if x + t > x1:
                return
            d = h * .66
            bookish(k, i, (x + t / 2, y, z - d / 2 + r.uniform(-.006, .004)), h, t, d)
            x += t + .0008
            i += r.choice((1, 1, 1, 7))
        if r.random() < .35 and x < x1 - .08:                           # the last one leans on the row
            h, t = min(r.uniform(.19, .22), top), .024
            a = r.uniform(8, 16)
            bookish(k, i, (x + t / 2 + math.sin(math.radians(a)) * h, y, z - h * .33), h, t, h * .66, lean=a)
            x += t + math.sin(math.radians(a)) * h + .02
            i += 1


PLAIN = (.55, .01, .95, .11)             # where a carton is just its own color


def faces(name):
    side = (name, PLAIN)
    return {"f": name, "k": name, "l": side, "r": side, "t": side, "b": side}


def carton(k, name, at, turn=0.0, size=None, lie=False):
    w, h, d = size or BOX[name]
    with k.push(at, (0, turn, 0)):
        if lie:
            k.push((0, d / 2, 0), (-90, 0, 0))
            k.box((w, h, d), (0, 0, 0), PAPER.of((1, 1, 1), wear=.3), bevel=.0012, prints=faces(name))
            k.pop()
        else:
            k.box((w, h, d), (0, h / 2, 0), PAPER.of((1, 1, 1), wear=.3), bevel=.0012, prints=faces(name))
    return w


def can(k, name, at, turn=None, crushed=0.0):
    r, h = CANS[name]
    turn = k.r.uniform(-25, 25) if turn is None else turn
    drink = name.startswith(("soda", "beer", "energy"))
    spray = name.startswith("spray")
    with k.push(at, (0, turn, 0)):
        m = STEEL.of("c9cccf")
        if k.lod == 2:
            k.cyl(r, h, (0, h / 2, 0), PAPER.of((1, 1, 1), wear=.8), sides=22, bevel=0, wrap=name, least=6)
            return r
        if drink:
            pr = [(r * .72, 0), (r * .78, .003), (r, .012), (r, h - .014), (r * .82, h - .003), (r * .84, h), (r * .78, h), (r * .74, h - .004), (0, h - .004)]
            band = 2
        elif spray:
            pr = [(r * .96, 0), (r, .002), (r, h * .80), (r * .97, h * .82), (r * .55, h * .87), (r * .5, h * .875), (r * .5, h * .885), (0, h * .885)]
            band = 1
        else:
            pr = [(r * .92, .002), (r * 1.02, 0), (r * 1.02, .004), (r, .005), (r, h - .005), (r * 1.02, h - .004), (r * 1.02, h), (r * .95, h), (r * .93, h - .003), (0, h - .003)]
            band = 3
        k.lathe(pr, (0, 0, 0), m, sides=18, print_band=(band, name, 1.0, 0.0), least=8)
        # The print is paper on the can: lathe gives the whole band the print, the rest stays metal.
        if drink:
            k.box((.012, .0012, .020), (0, h - .003, .006), STEEL, fine=1)
        if spray:
            k.cyl(r * .82, h * .13, (0, h * .935, 0), PLASTIC.of({"spray_red": "b3261e", "spray_black": "161616", "spray_blue": "2d7fc0"}[name]), sides=16)
        if name == "paint_can":
            k.tube(k.arc(r * 1.06, 200, 340, 8, "xy", (0, h * .92, r * .15)), .0018, STEEL, 5, fine=1)
    return r


def bottle(k, name, at, turn=None, full=1.0):
    col, r, sh, h, nr, cap = BOTTLE[name]
    turn = k.r.uniform(-14, 14) if turn is None else turn
    glass = Mat("chrome", col, wear=0)
    with k.push(at, (0, turn, 0)):
        s = 14
        if k.lod == 2:
            k.lathe([(0, 0), (r, 0), (r, sh), (nr, h - .02), (nr, h), (0, h)], (0, 0, 0), glass, sides=18, least=5, print_band=None)
            return r
        square = name in ("whiskey_oak", "gin", "rum")
        k.lathe([(0, .004), (r * .7, 0), (r * .95, .002), (r, .009), (r, sh), (r * .93, sh + r * .35), (r * .55, sh + r * .95), (nr * 1.02, sh + r * 1.35), (nr, h - .035), (nr * 1.18, h - .032), (nr * 1.18, h - .024)],
                (0, 0, 0), glass, sides=4 if False else s, least=7, angle=50)
        k.cyl(nr * 1.25, .026, (0, h - .013, 0), PLASTIC.of(cap) if name not in ("beer_brown", "beer_green") else STEEL.of(cap), sides=12, bevel=.002)
        lh = min(sh * .62, .10)
        k.cyl(r + .0006, lh, (0, sh * .46, 0), PAPER.of((1, 1, 1), wear=.3), sides=s, open_=True, wrap=name, least=7)
        if name in ("wine_red", "wine_white", "champagne", "wine_cheap"):
            k.cyl(nr * 1.12, .065, (0, h - .045, 0), PLASTIC.of(cap), sides=10, bevel=0, fine=1)
    return r


def jug(k, name, at, turn=0.0):
    col, r, h = JUGS[name]
    with k.push(at, (0, turn, 0)):
        if name == "water":
            k.lathe([(0, 0), (r * .9, 0), (r, .008), (r, h * .35), (r * .92, h * .40), (r, h * .45), (r, h * .72), (r * .5, h * .9), (r * .42, h * .93)], (0, 0, 0), PLASTIC.of(col), sides=14, least=6)
            k.cyl(r * .45, .014, (0, h * .96, 0), PLASTIC.of("f1f0ea"), sides=12)
            k.cyl(r + .0008, h * .22, (0, h * .58, 0), PAPER.of((1, 1, 1), wear=.6), sides=14, open_=True, wrap=name, least=6)
            return r
        k.box((r * 1.9, h * .74, r * 1.3), (0, h * .37, 0), PLASTIC.of(col), bevel=.014)
        k.lathe([(r * .75, 0), (r * .5, h * .12), (.02, h * .2)], (r * .25, h * .73, 0), PLASTIC.of(col), sides=12, squash=(1, .8))
        k.cyl(.022, .02, (r * .25, h * .95, 0), PLASTIC.of({"milk": "2d5fc0", "bleach": "d9b020"}.get(name, "1a1a1a")), sides=12)
        k.tube([(-r * .1, h * .88, 0), (-r * .62, h * .86, 0), (-r * .82, h * .72, 0)], .011, PLASTIC.of(col), 8, fine=2)
        k.pane(r * 1.6, h * .42, (0, h * .36, r * .652), name, crop=(.25, 0, .75, 1), gloss=.5)
    return r


def pouch(k, name, at, turn=0.0, lie=False):
    w, h, d = BAGS[name]
    heavy = name in ("flour", "sugar", "rice", "dogfood", "cement", "ice")
    with k.push(at, (0, turn, 0)):
        if lie:
            k.push((0, d / 2, 0), (-90, 0, 0))
        else:
            k.push((0, h / 2, 0))
        nx, ny = (5, 7) if k.lod == 0 else (3, 3) if k.lod == 1 else (2, 1)
        o = k.r.uniform(0, 9)
        v, f, uv, pr = [], [], [], []
        for s in (1, -1):
            b = len(v)
            for j in range(ny + 1):
                for i in range(nx + 1):
                    a, c = i / nx * 2 - 1, j / ny * 2 - 1
                    full = (1 - abs(a) ** (6 if heavy else 2.6)) * (1 - abs(c) ** (9 if heavy else 3.2))
                    z = d / 2 * full ** .5 * (1 + .10 * math.sin(a * 5 + o + c * 7)) if full > 0 else 0
                    v.append((a * w / 2 * (1 - .03 * (1 - abs(c))), c * h / 2, s * z))
            for j in range(ny):
                for i in range(nx):
                    q = [b + j * (nx + 1) + i, b + j * (nx + 1) + i + 1, b + (j + 1) * (nx + 1) + i + 1, b + (j + 1) * (nx + 1) + i]
                    t = [(i / nx, j / ny), ((i + 1) / nx, j / ny), ((i + 1) / nx, (j + 1) / ny), (i / nx, (j + 1) / ny)]
                    f.append(q if s > 0 else q[::-1])
                    uv.append(t if s > 0 else t[::-1])
                    pr.append(name)
        k.add(v, f, PAPER.of((1, 1, 1), wear=.25 if heavy else .8), uv, prints=pr, angle=70)
        k.pop()
    return w


def smokes(k, i, at, turn=0.0, lie=False):
    names = ["smokes_kelp", "smokes_red", "smokes_gold", "smokes_menthol", "smokes_black"]
    n = names[i % 5]
    with k.push(at, (0, turn, 0)):
        k.box((.055, .087, .022), (0, .011 if lie else .0435, 0), PAPER.of((1, 1, 1), wear=.6), (-90, 0, 0) if lie else (0, 0, 0), bevel=.0012, prints={"f": n, "k": n, "l": n, "r": n})
    return .055


def record(k, i, at, turn=(0, 0, 0)):
    """Sleeve, its foot at `at`, the picture toward +z."""
    with k.push(at, turn):
        k.box((.315, .315, .0035), (0, .1575, 0), PAPER.of((1, 1, 1), wear=.35), bevel=0, prints={"f": "record_%d" % (i % RECORDS), "k": "record_%d" % ((i + 7) % RECORDS), "t": "record_%d" % (i % RECORDS)})


def fill(k, what, x0, x1, y, z, deep=.30, tall=.34, full=1.0, two=True):
    """Lines a shelf with products: fronts at z, several of each beside one another. what: which kinds."""
    r, x = k.r, x0
    while x < x1:
        kind = r.choice(what)
        kinds = {"box": FOOD, "meds": MEDS, "hard": HARD, "tins": TINS, "soda": SODAS, "beer": BEERS, "chips": CHIPS, "spirits": SPIRITS, "wine": WINES, "sacks": ["flour", "sugar", "coffee_drizzle", "coffee_gray", "candy_fish"],
                 "jugs": ["bleach", "wiper", "coolant"], "milk": ["milk"], "water": ["water"], "spray": ["spray_red", "spray_black", "spray_blue"], "paint": ["paint_can"], "oil": ["oil_can"], "ammo": ["ammo_9", "ammo_12", "ammo_556", "ammo_308"],
                 "cartons": ["smokes_carton"], "pets": ["dog_can", "dogtreats"], "bottles": ["beer_brown", "beer_green"], "sauce": ["hot_sauce", "ketchup"], "frozen": ["fishsticks", "pizza_frozen"], "pills": ["painkiller", "bandages", "condoms"]}[kind]
        n = r.choice(kinds)
        w, h, d = (BOX.get(n) or BAGS.get(n) or (None,) * 3)
        if w is None:
            rad = (CANS.get(n) or (BOTTLE[n][1], BOTTLE[n][3]) if n in CANS or n in BOTTLE else (JUGS[n][1], JUGS[n][2]))
            w, h, d = rad[0] * 2, rad[1], rad[0] * 2
        if h > tall:
            what = [q for q in what if q != kind] or ["tins"]
            if len(what) == 1 and what[0] == kind:
                return
            continue
        gap = .004 if n in BOX else .006
        many = max(1, min(int((x1 - x) / (w + gap)), r.choice((2, 3, 4)) if w < .15 else r.choice((1, 2))))
        if x + w > x1:
            return
        rows = 2 if two and k.lod == 0 and d < .10 and deep > .24 else 1
        high = max(1, min(int((tall - .02) / h), 3 if n in BOX or n in CANS else 1)) if h < .13 else 1
        for i in range(many):
            for back in range(rows):
                if r.random() > full:
                    continue
                for up in range(high if r.random() < .8 else max(high - 1, 1)):
                    p = (x + w / 2, y + up * h, z - d / 2 - back * (d + .01) - r.uniform(0, .012))
                    if n in BOX:
                        carton(k, n, p, r.uniform(-3, 3))
                    elif n in CANS:
                        can(k, n, p)
                    elif n in BAGS:
                        pouch(k, n, p, r.uniform(-6, 6))
                    elif n in BOTTLE:
                        bottle(k, n, p)
                    else:
                        jug(k, n, p, r.uniform(-5, 5))
            x += w + gap
        x += .012


def price_strip(k, x0, x1, y, z):
    k.box((x1 - x0, .028, .004), ((x0 + x1) / 2, y, z), PLASTIC.of("e8e4d8"), bevel=0, fine=2)
    x = x0 + .08
    while x < x1 - .05:
        k.pane(.05, .022, (x, y, z + .0024), "receipt", crop=(.06, .55, .94, .70), fine=1, tint=k.r.choice([(1, 1, 1), (1, 1, 1), (1, .85, .3)]))
        x += k.r.uniform(.11, .22)
