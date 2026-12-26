"""Fishing (src/world/fishing.gd): what comes up on the hook, the rod, the float, and what stands on the floating docks. A catch hangs
from its mouth: the hook is at zero, the tail far below, its back at -z, as long as the heaviest of its kind (data/water/fishing.json)."""
import math

from kit import CHROME, CLOTH, FABRIC, FOAM, LEAF, LEATHER, PAINT, PAPER, PLASTIC, RAW, RUBBER, STEEL, WOOD, ZINC, Mat, glow
from . import model
from .shops import BLACK, WHITE
from .things import HAND
from .tools import BRASS, HEAVY, SANS, TAU

GUMS = Mat("flesh", "a8504a")


def wet(shine=.42, tint=(1, 1, 1)):
    return Mat("paper", tint, wear=shine)


def hook(k, big=1.0):
    """Through the lip, the line's knot on top."""
    b = big
    k.tube([(0, .030 * b, 0), (0, -.012 * b, .001), (0, -.024 * b, .008 * b), (0, -.022 * b, .018 * b), (0, -.010 * b, .021 * b)], (.0011 * b, .0011 * b, .0011 * b, .0010 * b, .0003), CHROME, 5)
    k.ball(.0022 * b, (0, .031 * b, 0), Mat("plastic", "c8d8d8"), 5, fine=1)


def sheet2(k, v, f, uvs, name, mat):
    """Both sides of something thin."""
    k.add(v, f + [q[::-1] for q in f], mat, uvs + [q[::-1] for q in uvs], None, angle=80, prints=[name] * len(f) * 2)


def fin(k, foot, tips, name, x=0.0, spiny=0.0, mat=None):
    """foot and tips: as many (y, z), or (x, y, z), from front to back. spiny = m a ray sticks out of the skin between."""
    mat = mat or wet(.25)
    a = [p if len(p) == 3 else (x, *p) for p in foot]
    b = [p if len(p) == 3 else (x, *p) for p in tips]
    m = len(a) - 1
    n = max(int(round((6 if not spiny else 11) * (1, .55, .3)[k.lod])), 2)

    def on(row, t):
        i = min(int(t * m), m - 1)
        q = t * m - i
        return tuple(row[i][j] + (row[i + 1][j] - row[i][j]) * q for j in range(3))
    v, f, uv = [], [], []
    ts = [i / n for i in range(n + 1)]
    if spiny and k.lod < 2:
        ts = [i / (2 * n) for i in range(2 * n + 1)]
    for i, t in enumerate(ts):
        p, q = on(a, t), on(b, t)
        s = 1.0 if not spiny or k.lod == 2 or i % 2 == 0 else 1 - spiny
        v += [p, tuple(p[j] + (q[j] - p[j]) * s for j in range(3))]
    for i in range(len(ts) - 1):
        f.append((2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1))
        uv.append([(ts[i], .02), (ts[i + 1], .02), (ts[i + 1], .98), (ts[i], .98)])
    sheet2(k, v, f, uv, name, mat)
    if spiny and k.lod == 0:
        for i in range(0, len(ts), 2):
            p, q = on(a, ts[i]), on(b, ts[i])
            k.tube([p, tuple(p[j] + (q[j] - p[j]) * 1.03 for j in range(3))], (.0016, .0004), Mat("plastic", "6a4326"), 4)


def body(k, long, rows, name, blind=None, power=1.0):
    """rows: [share of its length, half thick, back, belly] in shares of the length; back and belly from the line it hangs on."""
    many = k.sides(20, 8)
    many += many % 2
    fine = []
    per = (3, 1, 1)[k.lod]
    for i in range(len(rows) - 1):
        for j in range(per):
            t = j / per
            e = t * t * (3 - 2 * t) * .35 + t * .65
            fine.append([a + (b - a) * (t if n == 0 else e) for n, (a, b) in enumerate(zip(rows[i], rows[i + 1]))])
    fine.append(rows[-1])
    if k.lod == 2:
        fine = fine[::2] + ([fine[-1]] if len(fine) % 2 == 0 else [])
    v, f, uv, pr = [], [], [], []
    end = fine[-1][0]
    for t, w, up, dn in fine:
        for j in range(many):
            a = TAU * j / many
            s, c = math.sin(a), math.cos(a)
            mid, h = (dn - up) / 2, (dn + up) / 2
            v.append((math.copysign(abs(s) ** power, s) * w * long, -t * long, (mid - c * h) * long))
    for i in range(len(fine) - 1):
        for j in range(many):
            q = (j + 1) % many
            f.append((i * many + j, i * many + q, (i + 1) * many + q, (i + 1) * many + j))
            y0, y1 = (1 - min(e, many - e) / (many / 2) for e in (j, j + 1))
            u0, u1 = fine[i][0] / end, fine[i + 1][0] / end
            uv.append([(u0, .02 + y0 * .96), (u0, .02 + y1 * .96), (u1, .02 + y1 * .96), (u1, .02 + y0 * .96)])
            pr.append(name if blind is None or j < many / 2 else blind)
    f += [tuple(range(many))[::-1], tuple((len(fine) - 1) * many + j for j in range(many))]
    uv += [None, None]
    for _ in range(2):
        uv[-1 - _] = [(.5, .5)] * many
        pr.append(name)
    k.add(v, f, wet(), uv, None, angle=70, prints=pr, closed=True)


def eyes(k, l, rows, at, r, name, sides=(1, -1)):
    """at: [share of its length, z in shares]: they sit in the skin."""
    t, z = at
    i = max(j for j in range(len(rows)) if rows[j][0] <= t)
    q = (t - rows[i][0]) / (rows[i + 1][0] - rows[i][0])
    w, up, dn = (a + (b - a) * q for a, b in zip(rows[i][1:], rows[i + 1][1:]))
    x = w * math.sqrt(max(1 - ((z - (dn - up) / 2) / ((dn + up) / 2)) ** 2, .1)) * l - r * .30
    y, z = -t * l, z * l
    for s in sides:
        k.ball(r * 1.12, (s * (x - r * .55), y, z), BLACK, 10, fine=2)
        k.push((s * (x + r * .42), y, z), (0, 90 * s, 0))
        n = k.sides(12, 6)
        pts = [(0, 0, r * .22)] + [(math.cos(TAU * i / n) * r, math.sin(TAU * i / n) * r, 0) for i in range(n)]
        k.add(pts, [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], wet(.49), [[(.5, .5)] + [(.5 + .5 * math.cos(TAU * q / n), .5 + .5 * math.sin(TAU * q / n)) for q in (i, i + 1)] for i in range(n)], None, angle=80, prints=[name] * n)
        k.pop()


def jaw(k, l, w, z, c, gape=24, teeth=0):
    """The lower jaw hangs open: gums inside, and what bites."""
    k.push((0, -.082 * l, z), (gape, 0, 0))
    n = 7 if k.lod == 0 else 5
    out = [(math.sin(math.pi * (i / (n - 1) - .5)) * w, math.cos(math.pi * (i / (n - 1) - .5)) * .085 * l, 0) for i in range(n)]
    low = [(x * .8, y * .86, w * .55) for x, y, _z in out]
    v = out + low
    f = [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)] + [tuple(range(n, 2 * n))]
    k.add(v, f + [q[::-1] for q in f], c, angle=70)
    k.add(out, [tuple(range(n)), tuple(range(n))[::-1]], GUMS)
    if teeth and k.lod == 0:
        for i in range(teeth):
            a = math.pi * ((i + .5) / teeth - .5)
            k.cyl(w * .06, w * .32, (math.sin(a) * w * .86, math.cos(a) * .078 * l, -w * .14), Mat("ceramic", "e8e2d0"), (-90, 0, 0), 4, r2=.0002)
    k.pop()


def tail(k, l, at, spread, deep, name, notch=.35, thick=.012):
    y, z0, z1 = at
    tips = []
    for i in range(9):
        t = i / 8 * 2 - 1
        tips.append((-(at[0] + deep * (1 - notch * (1 - abs(t) ** 1.3))) * l, (z0 + z1) / 2 * l + t * spread * l))
    fin(k, [(-y * l, (z0 + (z1 - z0) * i / 8) * l) for i in range(9)], tips, name)


SALMON = [[.004, .012, .010, .012], [.03, .026, .022, .024], [.08, .042, .044, .046], [.15, .056, .070, .074], [.24, .066, .092, .096], [.36, .072, .104, .110], [.50, .068, .098, .106], [.63, .054, .080, .084], [.76, .034, .054, .056], [.85, .020, .040, .040], [.90, .012, .042, .042]]


def salmon(k, l, name, fins, chin, big):
    body(k, l, [[t, w * big, a * big, b * big] for t, w, a, b in SALMON], name)
    eyes(k, l, [[t, w * big, a * big, b * big] for t, w, a, b in SALMON], (.070, -.012), .0125 * l, "skin_eye_gold")
    jaw(k, l, .030 * big * l, .026 * l, chin, 22, 7)
    b = big
    fin(k, [(-(.40 + .03 * i) * l, -(.103 - .002 * i) * b * l) for i in range(5)], [(-(.44 + .035 * i) * l, -(.185 - .021 * i) * b * l) for i in range(5)], fins)
    fin(k, [(-(.735 + .008 * i) * l, -.058 * b * l) for i in range(3)], [(-(.760 + .010 * i) * l, -(.085 - .004 * i) * b * l) for i in range(3)], fins)          # the little fat one
    fin(k, [(-(.645 + .025 * i) * l, (.079 - .008 * i) * b * l) for i in range(5)], [(-(.700 + .025 * i) * l, (.140 - .018 * i) * b * l) for i in range(5)], fins)
    for s in (1, -1):
        fin(k, [(s * .055 * b * l, -(.205 + .007 * i) * l, (.055 - .004 * i) * l) for i in range(4)], [(s * (.105 - .012 * i) * l, -(.300 + .004 * i) * l, (.092 - .016 * i) * l) for i in range(4)], fins)
        fin(k, [(s * .030 * l, -(.520 + .010 * i) * l, .100 * b * l) for i in range(4)], [(s * (.060 - .008 * i) * l, -(.590 + .004 * i) * l, (.128 - .008 * i) * b * l) for i in range(4)], fins)
    tail(k, l, (.895, -.042 * b, .042 * b), .125 * b, .115, fins, .30)


@model("fishing", "coho", 2)
def coho(k, n):
    salmon(k, .78, "skin_coho", "skin_fin_silver", PAINT.of("b8bcb8"), .96 + .08 * n)
    hook(k, 1.1)


@model("fishing", "chinook", 2)
def chinook(k, n):
    salmon(k, 1.05, "skin_chinook", "skin_fin_silver", PAINT.of("4a4e48"), 1.12 + .07 * n)
    hook(k, 1.5)


HERRING = [[.004, .010, .010, .016], [.04, .022, .026, .036], [.12, .036, .052, .064], [.28, .044, .074, .096], [.46, .044, .074, .104], [.64, .032, .056, .076], [.78, .018, .036, .042], [.87, .010, .030, .032]]


@model("fishing", "herring", 1)
def herring(k, n):
    l = .28
    body(k, l, HERRING, "skin_herring")
    eyes(k, l, HERRING, (.055, -.006), .019 * l, "skin_eye_silver")
    jaw(k, l, .018 * l, .022 * l, PAINT.of("c8d0d2"), 30)
    fin(k, [(-(.44 + .022 * i) * l, -.071 * l) for i in range(5)], [(-(.47 + .025 * i) * l, -(.150 - .016 * i) * l) for i in range(5)], "skin_fin_silver")
    fin(k, [(-(.68 + .024 * i) * l, (.066 - .008 * i) * l) for i in range(5)], [(-(.71 + .024 * i) * l, (.098 - .010 * i) * l) for i in range(5)], "skin_fin_silver")
    for s in (1, -1):
        fin(k, [(s * .034 * l, -(.20 + .008 * i) * l, .055 * l) for i in range(3)], [(s * .062 * l, -(.30 + .006 * i) * l, (.086 - .012 * i) * l) for i in range(3)], "skin_fin_silver")
    tail(k, l, (.865, -.030, .032), .130, .150, "skin_fin_silver", .55)
    hook(k, .7)


DEEP = [[.004, .012, .012, .016], [.035, .030, .036, .038], [.10, .058, .092, .078], [.20, .076, .150, .122], [.33, .082, .176, .146], [.48, .072, .164, .140], [.62, .050, .122, .108], [.74, .028, .070, .066], [.84, .018, .052, .050]]


def spiny_fish(k, l, name, fins, tall, chin, ray, eye, big_eye):
    body(k, l, [[t, w, a * tall, b * tall] for t, w, a, b in DEEP], name)
    eyes(k, l, [[t, w, a * tall, b * tall] for t, w, a, b in DEEP], (.098, -.032 * tall), big_eye * l, eye)
    jaw(k, l, .034 * l, .030 * l, chin, 26)
    top = [(.215, .152), (.28, .168), (.36, .174), (.44, .168), (.52, .152)]
    fin(k, [(-t * l, -z * tall * .97 * l) for t, z in top], [(-(t + .035) * l, -(z * tall + ray * (.62, 1, .95, .80, .55)[i]) * l) for i, (t, z) in enumerate(top)], fins, spiny=.42)
    fin(k, [(-t * l, -z * tall * .96 * l) for t, z in ((.525, .152), (.58, .137), (.64, .115), (.70, .088))], [(-(t + .055) * l, -(z * tall + ray * m) * l) for t, z, m in ((.525, .152, .80), (.58, .137, 1.05), (.64, .115, .90), (.68, .095, .40))], fins)
    fin(k, [(-t * l, z * tall * .96 * l) for t, z in ((.56, .124), (.61, .110), (.66, .092), (.71, .074))], [(-(t + .055) * l, (z * tall + ray * m) * l) for t, z, m in ((.56, .124, .45), (.61, .110, .95), (.66, .092, .80), (.69, .08, .3))], fins)
    for s in (1, -1):
        fin(k, [(s * .074 * l, -(.225 + .012 * i) * l, (.020 + .012 * i) * l) for i in range(4)], [(s * (.150 - .010 * i) * l, -(.36 + .012 * i) * l, (-.015 + .040 * i) * l) for i in range(4)], fins)
        fin(k, [(s * .030 * l, -(.27 + .012 * i) * l, .138 * tall * l) for i in range(3)], [(s * .062 * l, -(.41 + .006 * i) * l, (.175 - .012 * i) * tall * l) for i in range(3)], fins)
    tail(k, l, (.835, -.052 * tall, .050 * tall), .115, .150, fins, .10)
    hook(k, .9)


@model("fishing", "perch", 1)
def perch(k, n):
    spiny_fish(k, .38, "skin_perch", "skin_fin_silver", 1.04, PAINT.of("9a9c94"), .055, "skin_eye_silver", .021)


@model("fishing", "rockfish", 2)
def rockfish(k, n):
    spiny_fish(k, .50, "skin_rockfish", "skin_fin_spiny", .98 + .06 * n, PAINT.of("a8652c"), .095, "skin_eye_gold", .027)
    if k.lod == 0:                                     # spines on its head
        for s in (1, -1):
            for t, z in ((.10, .075), (.13, .098), (.165, .118)):
                k.cyl(.0022, .016, (s * .018, -t * .5, -z * .5), Mat("plastic", "8a4a20"), (-55, 0, s * -14), 4, r2=.0003)


LING = [[.004, .020, .012, .018], [.03, .044, .024, .034], [.09, .062, .042, .052], [.17, .070, .058, .066], [.28, .064, .066, .076], [.42, .054, .064, .076], [.58, .042, .054, .060], [.74, .028, .040, .040], [.86, .015, .028, .026]]


@model("fishing", "lingcod", 1)
def lingcod(k, n):
    l = 1.10
    body(k, l, LING, "skin_lingcod")
    eyes(k, l, LING, (.070, -.022), .012 * l, "skin_eye_green")
    jaw(k, l, .046 * l, .034 * l, PAINT.of("6a6850"), 34, 11)
    if k.lod == 0:                                     # it is mostly mouth, and the mouth is mostly teeth
        for i in range(9):
            a = math.pi * ((i + .5) / 9 - .5)
            k.cyl(.0022, .016, (math.sin(a) * .036, -.030 - .02 * abs(math.sin(a)), .022 + .010 * math.cos(a)), Mat("ceramic", "e8e2d0"), (60, 0, 0), 4, r2=.0003)
    top = [(.19, .058), (.27, .065), (.36, .066), (.45, .062), (.51, .057)]
    fin(k, [(-t * l, -z * .97 * l) for t, z in top], [(-(t + .02) * l, -(z + (.030, .048, .045, .038, .012)[i]) * l) for i, (t, z) in enumerate(top)], "skin_fin_brown", spiny=.45)
    top = [(.525, .056), (.60, .052), (.68, .045), (.76, .038), (.81, .032)]
    fin(k, [(-t * l, -z * .97 * l) for t, z in top], [(-(t + .03) * l, -(z + (.030, .062, .058, .044, .014)[i]) * l) for i, (t, z) in enumerate(top)], "skin_fin_brown")
    top = [(.52, .066), (.60, .058), (.68, .047), (.76, .038), (.80, .032)]
    fin(k, [(-t * l, z * .96 * l) for t, z in top], [(-(t + .03) * l, (z + (.012, .036, .038, .032, .010)[i]) * l) for i, (t, z) in enumerate(top)], "skin_fin_brown")
    for s in (1, -1):                                 # like fans
        fin(k, [(s * .064 * l, -(.205 + .010 * i) * l, (.000 + .014 * i) * l) for i in range(5)], [(s * (.140 - .006 * abs(i - 2)) * l, -(.285 + .014 * i - .008 * (i - 2) ** 2) * l, (-.050 + .042 * i) * l) for i in range(5)], "skin_fin_brown")
        fin(k, [(s * .024 * l, -(.225 + .008 * i) * l, .068 * l) for i in range(3)], [(s * .050 * l, -(.320 + .004 * i) * l, (.105 - .010 * i) * l) for i in range(3)], "skin_fin_brown")
    tail(k, l, (.855, -.028, .026), .068, .115, "skin_fin_brown", .04)
    hook(k, 1.5)


DOG = [[.002, .012, .008, .006], [.03, .030, .018, .016], [.08, .044, .030, .028], [.16, .054, .044, .040], [.27, .058, .056, .050], [.42, .052, .056, .050], [.56, .038, .044, .038], [.68, .024, .030, .026], [.78, .017, .020, .018], [.86, .009, .014, .012]]


@model("fishing", "dogfish", 1)
def dogfish(k, n):
    l = 1.0
    body(k, l, DOG, "skin_dogfish")
    eyes(k, l, DOG, (.088, -.004), .012 * l, "skin_eye_green")
    k.push((0, -.082 * l, .029 * l), (-6, 0, 0))      # the mouth of a shark is underneath
    k.tube([(math.sin(a) * .026, -.012 + .012 * math.cos(a), 0) for a in [math.pi * (i / 8 - .5) for i in range(9)]], .0028, GUMS.shade(.6), 5)
    k.pop()
    g = "skin_fin_shark"
    for y, z, h, d in ((.30, .055, .075, .085), (.645, .031, .050, .065)):      # each with a spine in front
        fin(k, [(-(y + d * i / 3) * l, -(z - .004 * i) * l) for i in range(4)], [(-(y + .055 + .022 * i) * l, -(z + h * (1, .78, .45, .16)[i]) * l) for i in range(4)], g)
        k.cyl(.0032, .046, (0, -(y - .004) * l, -(z + .014) * l), Mat("ceramic", "c9c2b0"), (-62, 0, 0), 5, r2=.0004, fine=2)
    for s in (1, -1):
        fin(k, [(s * .050 * l, -(.255 + .020 * i) * l, .022 * l) for i in range(4)], [(s * (.150 - .030 * i) * l, -(.360 + .006 * i) * l, (.062 - .006 * i) * l) for i in range(4)], g)
        fin(k, [(s * .022 * l, -(.545 + .016 * i) * l, .036 * l) for i in range(4)], [(s * (.058 - .010 * i) * l, -(.600 + .010 * i) * l, .052 * l) for i in range(4)], g)
    fin(k, [(-(.80 + .02 * i) * l, -.010 * l) for i in range(5)], [(-(.875 + .036 * i) * l, -(.075 + .020 * i) * l) for i in range(5)], g)      # the tail is longer on top
    fin(k, [(-(.80 + .02 * i) * l, .006 * l) for i in range(5)], [(-(.875 + .018 * i) * l, (.062 - .022 * i) * l) for i in range(5)], g)
    fin(k, [(-.86 * l, .006 * l), (-.86 * l, -.004 * l), (-.86 * l, -.012 * l)], [(-.945 * l, -.026 * l), (-.975 * l, -.085 * l), (-1.02 * l, -.150 * l)], g)
    hook(k, 1.3)


@model("fishing", "flounder", 1)
def flounder(k, n):
    """Flat, both eyes on one side, white on the other. Its bars of orange and black are what one knows it by."""
    l = .55
    rows = [[.004, .010, .014, .016], [.04, .020, .040, .044], [.11, .030, .105, .110], [.22, .036, .190, .195], [.36, .038, .245, .250], [.50, .034, .235, .240], [.64, .024, .165, .170], [.76, .015, .075, .078], [.84, .011, .050, .050]]
    body(k, l, rows, "skin_flounder", "skin_blind", .8)
    for y, z in ((.085, -.030), (.115, .020)):
        eyes(k, l, rows, (y, z), .017 * l, "skin_eye_gold", (1,))
    k.tube([(.006 * l, -.012 * l, .012 * l), (.016 * l, -.042 * l, .034 * l), (.020 * l, -.066 * l, .040 * l)], .0022, GUMS.shade(.5), 5, fine=2)
    for s in (-1, 1):
        at = [(t, (up if s < 0 else dn)) for t, _w, up, dn in rows[2:-1]]
        fin(k, [(-t * l, s * z * .97 * l) for t, z in at], [(-(t + .025) * l, s * (z + (.020, .052, .072, .074, .056, .014)[i]) * l) for i, (t, z) in enumerate(at)], "skin_fin_star")
    fin(k, [(.034 * l, -(.225 + .008 * i) * l, (-.02 + .015 * i) * l) for i in range(4)], [(.075 * l, -(.33 - .008 * abs(i - 1.5)) * l, (-.055 + .035 * i) * l) for i in range(4)], "skin_fin_star")
    tail(k, l, (.835, -.050, .050), .095, .160, "skin_fin_star", -.12)
    hook(k, 1.0)


@model("fishing", "kelp", 2)
def kelp(k, n):
    """A stalk with a bulb, blades with a frill, and whoever lived on it."""
    l = .9
    olive = LEAF.of("6a5a1c")
    k.tube([(0, .01, 0), (.012, -.12, .006), (-.010, -.26, -.008), (.004, -.36, .004)], (.006, .007, .008, .013), olive.shade(.8), 8)
    k.lathe([(.012, .035), (.024, .018), (.030, -.004), (.024, -.026), (.008, -.038)], (.004, -.385, .004), Mat("plastic", "7a6420", wear=0), sides=14)
    for i in range((9, 7, 5)[k.lod]):
        a = i * 2.4 + n
        long = l * (.36 + .22 * k.r.random())
        wide = .030 + .014 * k.r.random()
        m = (12, 5, 3)[k.lod]
        side = (math.cos(a), math.sin(a))
        rows = []
        y0 = -.40 if i < 6 else -.14 - .06 * (i - 6)
        for j in range(m + 1):
            t = j / m
            r = .012 + .055 * math.sin(t * 2.2) + .012 * math.sin(t * 9 + i)
            c = (side[0] * r, y0 - t * long, side[1] * r)
            w = wide * math.sin(math.pi * min(t * .9 + .08, 1)) ** .6
            frill = .010 * math.sin(t * 34 + i)
            rows.append([(c[0] - side[1] * w + side[0] * frill, c[1], c[2] + side[0] * w + side[1] * frill), (c[0] + side[0] * .004, c[1], c[2] + side[1] * .004), (c[0] + side[1] * w - side[0] * frill, c[1], c[2] - side[0] * w - side[1] * frill)])
        for g in (rows, [r_[::-1] for r_ in rows]):
            k.loft(g, olive.shade(.72 + (i * 37 % 10) * .055), caps=False, close=False, angle=70)
    if k.lod == 0:                                    # a crab holds on
        k.push((.030, -.37, .020), (20, 40, 65), .55)
        c = Mat("plastic", "9a4a24")
        k.ball(.022, (0, 0, 0), c, 12, squash=(1.25, .5, 1))
        for s in (-1, 1):
            for q in range(4):
                k.tube([(s * .020, 0, -.012 + q * .009), (s * .038, .010, -.018 + q * .013), (s * .048, -.010, -.022 + q * .016)], (.003, .0024, .001), c.shade(.85), 4)
            k.tube([(s * .018, 0, .018), (s * .030, .002, .032), (s * .020, .002, .046)], (.003, .004, .006), c, 5)
            k.ball(.0025, (s * .007, .010, .021), BLACK, 5)
        k.pop()
    hook(k, 1.0)


@model("fishing", "boot", 2)
def boot(k, n):
    """Somebody's left one. It hangs by the pull strap at its heel, toe down and forward."""
    c = (LEATHER.of("3a2a1c"), RUBBER.of("3f4a34"))[n]
    s = k.sides(18, 8)
    way = [(-.030, .050, .052, .004), (-.10, .049, .052, .002), (-.17, .046, .050, .000), (-.215, .046, .060, -.012), (-.25, .047, .086, -.040), (-.278, .048, .118, -.070), (-.298, .046, .128, -.080)]
    rings = [[(math.sin(TAU * j / s) * w, y, math.cos(TAU * j / s) * d + z) for j in range(s)] for y, w, d, z in way]
    k.loft(rings, c.shade(.9), caps=False, angle=60)
    k.loft([[(x * .90, y - .002, z * .90) for x, y, z in r] for r in rings[:4]][::-1], BLACK, caps=False, angle=60)
    k.tube([(math.sin(TAU * j / s) * .049, -.030, math.cos(TAU * j / s) * .051 + .004) for j in range(s)], .0045, c.shade(.75), 6, close=True)
    k.loft([[(math.sin(TAU * j / s) * w, y, math.cos(TAU * j / s) * d - .080) for j in range(s)] for y, w, d in ((-.296, .051, .134), (-.302, .053, .137), (-.316, .053, .137), (-.319, .049, .133))], RUBBER.of("1c1a18"), angle=50)
    k.box((.090, .022, .070), (0, -.327, .022), RUBBER.of("1c1a18"), bevel=.004)
    for i in range(6):
        k.box((.088, .006, .010), (0, -.321, -.030 - i * .028), RUBBER.of("151412"), bevel=0, fine=1)
    k.tube([(0, -.050, .052), (0, -.004, .050), (0, .002, .044), (0, -.040, .040)], .006, FABRIC.of("6a5a3a"), 5, flat=.3)
    if n == 0:                                        # laces, one undone
        for i in range(5):
            y = -.055 - i * .032
            z = -.050 if i < 4 else -.066
            for q in (-1, 1):
                k.cyl(.0042, .004, (q * .024, y, z + .004), BRASS, (90, 0, 0), 8, fine=1)
                k.tube([(q * .024, y, z - .001), (0, y - .015, z - .007), (-q * .024, y - .031, z - .001 - .012 * (i > 2))], .0022, FABRIC.of("c9a24a"), 4, fine=2)
        k.tube([(-.024, -.055, -.050), (-.050, -.09, -.060), (-.046, -.16, -.070), (-.058, -.24, -.066)], .0022, FABRIC.of("c9a24a"), 4)
        k.box((.030, .020, .003), (0, -.060, .056), FABRIC.of("e8e0cc"), (6, 0, 0), bevel=0, fine=1)
        k.text("10", .010, (0, -.065, .0585), PAINT.of("8a2a1c"), (6, 0, 0), font=HEAVY, depth=.0006, fine=1)
    else:
        for y in (-.045, -.20):
            k.tube([(math.sin(TAU * j / s) * .0505, y, math.cos(TAU * j / s) * (.053 if y > -.1 else .059) + (.004 if y > -.1 else -.010)) for j in range(s)], .003, c.shade(1.4), 4, close=True, fine=1)
        k.cut(k.rounded(.030, .022, .006), .002, (.0475, -.11, .002), PAINT.of("c9b23a"), (0, 90, 0), fine=1)
    k.tube([(.02, -.31, -.12), (.036, -.36, -.10), (.028, -.42, -.12)], .0055, LEAF.of("4a4a1c"), 4, flat=.25)      # weed
    k.tube([(-.03, -.30, -.17), (-.04, -.35, -.18)], .005, LEAF.of("5a5a20"), 4, flat=.25)
    for i in range((9, 3, 0)[k.lod]):                 # barnacles
        a = k.r.uniform(-1.2, 1.2)
        k.lathe([(.006, 0), (.0035, .006), (.002, .006), (.0015, .002)], (math.sin(a) * .047 + .002 * a, k.r.uniform(-.24, -.14), math.cos(a) * .056 - .004), Mat("ceramic", "cfc9b8"), (90, 0, 0), sides=6)
    k.push((0, .0, .046))
    hook(k, 1.3)
    k.pop()


@model("fishing", "rod", 3)
def rod(k, n):
    """2.3 m of it, straight: src/render/rod.gdshader bends it toward -z, where the line runs. The hand is at zero."""
    blank = (Mat("plastic", "16222c"), Mat("plastic", "3a1210"), Mat("plastic", "1d2a1c"))[n]
    wrap = (Mat("plastic", "b8862c"), Mat("plastic", "c8c8c4"), Mat("plastic", "c85a1c"))[n]
    cork = FOAM.of("c08a58") if n != 1 else FOAM.of("26272a")
    s = 12
    k.lathe([(0, -.112), (.013, -.110), (.0165, -.100), (.0150, -.075), (.0140, -.060)], mat=RUBBER, sides=s)
    k.lathe([(.0145, -.060), (.0165, -.045), (.0160, .000), (.0140, .040)], mat=cork, sides=s)
    k.lathe([(.0125, .040), (.0135, .044), (.0135, .060), (.0125, .064)], mat=CHROME, sides=s)      # the seat of the reel: a hood, thread, another
    k.lathe([(.0118, .060), (.0118, .150)], mat=Mat("plastic", "101214"), sides=s)
    for i in range(7):
        k.lathe([(.0118, .128 + i * .003), (.0126, .1295 + i * .003), (.0118, .131 + i * .003)], mat=STEEL, sides=10, fine=1)
    k.lathe([(.0135, .148), (.0145, .152), (.0140, .166), (.0130, .168)], mat=CHROME, sides=s)
    k.lathe([(.0135, .166), (.0172, .180), (.0168, .240), (.0140, .285), (.0095, .300)], mat=cork, sides=s)
    for y in (-.03, -.012, .006, .195, .213, .231, .249):
        k.lathe([(.01655, y), (.01685, y + .001), (.01655, y + .002)], mat=cork.shade(.62), sides=s, fine=1)
    k.lathe([(.0088, .298), (.0094, .302), (.0086, .312)], mat=CHROME, sides=s, fine=1)
    ys = [.29, .6, .95, 1.3, 1.65, 2.0, 2.297]
    k.tube([(0, y, 0) for y in ys], [.0076 - .0060 * ((y - .29) / 2.01) ** .8 for y in ys], blank, 8, least=5)
    rad = lambda y: .0076 - .0060 * ((y - .29) / 2.01) ** .8
    if k.lod == 0:
        k.text(("GANNET 7-6 MEDIUM", "PORT HALLOWAY CUSTOM", "TIDEWATER 90")[n], .0048, (0, .40, .0078), Mat("plastic", "d8d2b8"), (0, 0, 90), font=SANS, depth=.0002, res=1)
        for y in (.335, .345, .475, .485):
            k.lathe([(rad(y) + .0004, y - .003), (rad(y) + .0009, y), (rad(y) + .0004, y + .003)], mat=wrap, sides=8)
    for i, (y, r) in enumerate(((.62, .0145), (.93, .0115), (1.20, .0090), (1.44, .0074), (1.66, .0060), (1.87, .0052), (2.07, .0046))):      # guides, the widest first
        b = rad(y)
        if k.lod < 2:
            k.lathe([(b + .0003, y - .020), (b + .0013, y - .014), (b + .0013, y + .014), (b + .0003, y + .020)], mat=wrap, sides=6 if k.lod else 8)
        far = b + r * 1.7
        k.tube([(0, y - .016, -b), (0, y - .004, -far + r * .7)], .0011, CHROME, 4, fine=1)
        k.tube([(math.cos(a) * r, y, -far - math.sin(a) * r) for a in [TAU * q / 12 for q in range(12)]], r * .16 + .0005, CHROME, 5, close=True)
        k.tube([(math.cos(a) * r * .84, y, -far - math.sin(a) * r * .84) for a in [TAU * q / 12 for q in range(12)]], r * .10 + .0003, BLACK, 4, close=True, fine=1)
        for q in (-1, 1):
            k.tube([(q * b * .6, y + .015, -b), (q * r * .9, y + .001, -far + r * .3)], .0010, CHROME, 4, fine=2)
    k.tube([(math.cos(a) * .0036, 2.298, -.004 - math.sin(a) * .0036) for a in [TAU * q / 10 for q in range(10)]], .0009, CHROME, 5, close=True)
    k.cyl(.0024, .016, (0, 2.290, 0), CHROME, sides=6, fine=1)
    # The reel hangs below: foot, stem, body, a spool full of line, the bail, a crank to the left.
    k.push((0, .100, 0))
    metal = (Mat("plastic", "2a2c30"), Mat("chrome", "b9bcc0"), Mat("plastic", "50544c"))[n]
    k.box((.010, .074, .005), (0, 0, -.0140), metal, bevel=.002)
    k.tube([(0, 0, -.014), (0, -.004, -.034), (0, .002, -.056)], (.0055, .0050, .0075), metal, 8)
    k.push((0, .004, -.074))
    k.lathe([(0, -.036), (.012, -.034), (.019, -.022), (.022, -.004), (.021, .012), (.024, .016), (.024, .022), (.010, .024)], mat=metal, sides=16)
    k.lathe([(.010, .024), (.0235, .025), (.0240, .028), (.0195, .031), (.0190, .048), (.0225, .052), (.0225, .056), (.014, .060), (.012, .066), (.006, .068), (0, .068)], mat=CHROME.of("c9a85a") if n != 1 else CHROME, sides=16)
    k.lathe([(.0196, .031), (.0216, .033), (.0216, .046), (.0192, .048)], mat=Mat("plastic", ("7ac0b8", "d8e0e0", "d8c83a")[n]), sides=16)
    for i in range(4):
        k.lathe([(.0217, .034 + i * .0033), (.0221, .0353 + i * .0033), (.0217, .0366 + i * .0033)], mat=Mat("plastic", ("5a9a94", "a8b0b0", "a89a2c")[n]), sides=12, fine=1)
    for q in (-1, 1):
        k.box((.006, .040, .012), (q * .0265, .030, 0), metal.shade(1.2), bevel=.002)
    k.tube([(-.0275, .046, 0), (-.022, .058, .016), (0, .062, .028), (.022, .058, .016), (.0275, .046, 0)], .0012, CHROME, 5)
    k.cyl(.0042, .007, (.0275, .044, .004), BRASS, (0, 0, 90), 8, fine=1)
    k.tube([(-.018, -.006, 0), (-.036, -.006, 0), (-.041, -.012, 0), (-.045, -.056, 0)], (.0036, .0034, .0036, .0030), CHROME, 6)
    k.push((-.058, -.056, 0), (0, 0, 90))
    k.lathe([(0, -.014), (.0065, -.013), (.0085, -.004), (.0070, .006), (.0040, .013)], mat=cork if n != 1 else RUBBER, sides=10)
    k.pop()
    k.cyl(.0065, .003, (.0225, -.006, 0), BRASS, (0, 0, 90), 10, fine=1)
    k.pop()
    k.pop()


@model("fishing", "bobber", 3)
def bobber(k, n):
    """At rest the water reaches its middle."""
    if n == 0:
        k.lathe([(.006, -.049), (.026, -.040), (.041, -.018), (.0447, -.0015)], mat=Mat("plastic", "f0efe8"), sides=18)
        k.lathe([(.0447, .0015), (.041, .018), (.026, .040), (.007, .049)], mat=Mat("plastic", "c81e12"), sides=18)
        k.lathe([(.0445, -.0025), (.0458, -.0015), (.0458, .0015), (.0445, .0025)], mat=BLACK, sides=18, fine=2)
        k.lathe([(.007, .048), (.0095, .050), (.0095, .058), (.006, .060)], mat=Mat("plastic", "c81e12"), sides=10)
        k.lathe([(.006, -.058), (.0085, -.056), (.0085, -.049), (.005, -.048)], mat=Mat("plastic", "f0efe8"), sides=10)
        k.tube([(0, .058, 0), (0, .070, 0), (.004, .073, 0), (.006, .068, 0)], .0011, BRASS, 5, fine=2)
        k.tube([(0, -.056, 0), (0, -.066, 0), (-.004, -.069, 0), (-.006, -.064, 0)], .0011, BRASS, 5, fine=2)
        k.cut([(-.010, -.005), (.012, -.001), (-.010, .005)], .0006, (0, .021, .0400), Mat("plastic", "f0efe8"), (-24, 0, 0), fine=1)
    elif n == 1:                                     # a slim one of balsa
        k.lathe([(.003, -.075), (.008, -.060), (.019, -.030), (.022, -.002)], mat=WOOD.of("b88a52"), sides=14)
        k.lathe([(.022, -.002), (.019, .020), (.010, .042), (.003, .050)], mat=Mat("plastic", "e8641c"), sides=14)
        k.tube([(0, -.10, 0), (0, .16, 0)], .0024, Mat("plastic", "e8641c"), 5)
        for y in (.09, .115, .14):
            k.lathe([(.0025, y - .006), (.0032, y - .005), (.0032, y + .005), (.0025, y + .006)], mat=BLACK, sides=8, fine=2)
        k.lathe([(.0222, -.004), (.0228, -.002), (.0222, 0)], mat=WHITE, sides=14, fine=1)
    else:                                            # foam, green over yellow
        k.lathe([(.005, -.052), (.022, -.046), (.031, -.030), (.032, -.001)], mat=FOAM.of("d8d23a"), sides=16)
        k.lathe([(.032, .001), (.031, .024), (.022, .042), (.005, .046)], mat=FOAM.of("1f8a4a"), sides=16)
        k.lathe([(.0315, -.003), (.0330, -.002), (.0330, .002), (.0315, .003)], mat=BLACK, sides=16, fine=2)
        k.tube([(0, -.062, 0), (0, .075, 0)], .0026, Mat("plastic", "e8e8e0"), 6)
        k.ball(.005, (0, .078, 0), Mat("plastic", "c81e12"), 8)


# ----------------------------------------------------------------------------------------------------- on the floating docks
@model("fishing", "bait_stand", 2)
def bait_stand(k, n):
    """1.5 x .95 x .5: a counter with a scale and a tub of herring on ice, a board with what fish bring, rods in a rack behind.
    Whoever sells stands behind it, at -z. The front is +z."""
    c = (PAINT.of("24506a"), PAINT.of("7a2f22"))[n]
    trim = PAINT.of("e4e0d2")
    w, h, d = 1.42, .90, .42
    k.box((w, h - .06, d - .03), (0, (h - .06) / 2 + .03, -.01), c.shade(.55), bevel=.004)
    for i in range(int((14, 7, 0)[k.lod])):           # boards, not all of one length of life
        m = (14, 7)[k.lod]
        x = -w / 2 + (i + .5) * w / m
        k.box((w / m - .006, h - .10, .016), (x, h / 2 + .01, d / 2 - .012), c.shade(.86 + .24 * k.r.random()), bevel=.002)
    for s in (-1, 1):
        k.box((.06, h - .02, .06), (s * (w / 2 - .01), h / 2, d / 2 - .02), trim, bevel=.006)
        k.box((.06, h - .02, .06), (s * (w / 2 - .01), h / 2, -d / 2 + .02), trim, bevel=.006)
    k.box((w - .06, .05, .024), (0, .055, d / 2 - .006), trim, bevel=.004)
    k.box((1.50, .035, .50), (0, h + .032, 0), ZINC.of("b4babc"), bevel=.006)
    k.box((1.50, .05, .010), (0, h + .012, .248), ZINC.of("a4aaac"), bevel=.003)
    k.text(("BAIT & TACKLE", "FRESH BAIT")[n], .115, (0, .62, d / 2 + .000), trim, font=HEAVY, depth=.012, width=1.18)
    k.text("WE BUY FISH BY THE POUND", .042, (0, .475, d / 2 + .000), PAINT.of("e8b83a"), font=SANS, depth=.007, fine=2)
    # prices, chalk on a board that hangs on the front
    k.box((.62, .30, .012), (-.30, .265, d / 2 + .006), WOOD.of("5a3a22"), bevel=.003)
    k.box((.58, .26, .006), (-.30, .265, d / 2 + .012), Mat("plastic", "1c2220"), bevel=0)
    chalk = Mat("paper", "e8e8e0")
    for i, (a, b) in enumerate((("chinook", "$14"), ("coho", "$9"), ("lingcod", "$8"), ("rockfish", "$7"), ("flounder", "$5"), ("herring", "$4"), ("perch", "$3"), ("dogfish", "$1"))):
        x, y = -.565 + (i // 4) * .29, .350 - (i % 4) * .056
        k.text(a, .021, (x, y, d / 2 + .0155), chalk, font=HAND, depth=0, align="LEFT", fine=1, res=1)
        k.text(b, .021, (x + .185, y, d / 2 + .0155), chalk.of("f0d060"), font=HAND, depth=0, align="LEFT", fine=1, res=1)
    k.box((.30, .17, .004), (.36, .30, d / 2 + .003), PAPER.of("f0ead2"), (0, 0, -2.5), bevel=0)
    k.text("RODS $35", .040, (.36, .325, d / 2 + .006), Mat("paper", "b02a1c"), (0, 0, -2.5), font=HEAVY, depth=0, fine=2)
    k.text("no loans. no exceptions, Dale", .0125, (.36, .262, d / 2 + .006), Mat("paper", "2a2a32"), (0, 0, -2.5), font=HAND, depth=0, fine=1, res=1)
    top = h + .0495
    # a tub of herring on ice
    k.push((-.42, top, -.01))
    W2, D2, H2 = .58, .34, .17
    for s in (-1, 1):
        k.box((W2, H2, .012), (0, H2 / 2, s * (D2 / 2 - .006)), PLASTIC.of("e4e8e6"), bevel=.004)
        k.box((.012, H2, D2), (s * (W2 / 2 - .006), H2 / 2, 0), PLASTIC.of("e4e8e6"), bevel=.004)
        k.box((W2 + .03, .014, .022), (0, H2, s * D2 / 2), PLASTIC.of("d4d8d6"), bevel=.004)
        k.box((.022, .014, D2 + .03), (s * W2 / 2, H2, 0), PLASTIC.of("d4d8d6"), bevel=.004)
    k.box((W2 - .02, .02, D2 - .02), (0, .115, 0), Mat("chrome", "dfeaf0"), bevel=0)
    for i in range((46, 14, 0)[k.lod]):
        g = k.r.uniform(.012, .024)
        k.box((g, g, g), (k.r.uniform(-.26, .26), .127, k.r.uniform(-.14, .14)), Mat("chrome", "e8f2f6"), (k.r.uniform(0, 90), k.r.uniform(0, 90), 0), bevel=0)
    for i in range((9, 5, 3)[k.lod]):
        m = (9, 5, 3)[k.lod]
        k.push((-.235 + i * .47 / max(m - 1, 1), .150 + .006 * (i % 2), k.r.uniform(-.012, .012)), (90 + k.r.uniform(-5, 5), k.r.uniform(-9, 9) + (180 if i % 4 == 1 else 0), 0), .9)
        k.push((0, .14, 0), (0, 90, 0))
        if k.lod == 0:
            herring_bare(k)
        else:
            k.ball(.12, (0, -.13, 0), Mat("chrome", "8a9aa4"), 8, squash=(.10, 1, .20))
        k.pop()
        k.pop()
    k.box((.16, .07, .003), (.17, .10, D2 / 2 + .003), PAPER.of("f0ead2"), (0, 0, 3), bevel=0, fine=2)
    k.text("HERRING", .017, (.17, .108, D2 / 2 + .0055), Mat("paper", "2a2a32"), (0, 0, 3), font=HAND, depth=0, fine=1, res=1)
    k.text("6 FOR $2", .013, (.17, .083, D2 / 2 + .0055), Mat("paper", "b02a1c"), (0, 0, 3), font=HAND, depth=0, fine=1, res=1)
    k.pop()
    # the scale, a dial on a post
    k.push((.18, top, -.04))
    red = PAINT.of("a82a1e")
    k.box((.24, .055, .22), (0, .028, 0), red, bevel=.012)
    k.lathe([(.020, .055), (.020, .075), (.05, .080)], mat=CHROME, sides=14)
    k.lathe([(0, .080), (.135, .080), (.150, .100), (.147, .100), (.132, .084), (0, .084)], mat=CHROME, sides=22)
    k.box((.045, .27, .030), (0, .185, -.095), red, bevel=.006)
    k.cyl(.105, .050, (0, .375, -.090), red, (90, 0, 0), 26, bevel=.006)
    k.cyl(.094, .004, (0, .375, -.063), PAPER.of("f2efe4"), (90, 0, 0), 26)
    for i in range((24, 12, 0)[k.lod]):
        a = TAU * i / (24, 12)[k.lod]
        k.box((.0022, .013 if i % 2 == 0 else .007, .001), (math.sin(a) * .080, .375 + math.cos(a) * .080, -.0605), BLACK, (0, 0, -math.degrees(a)), bevel=0)
    for i, t in enumerate(("0", "10", "20", "30")):
        a = TAU * i / 4
        k.text(t, .013, (math.sin(a) * .058, .3685 + math.cos(a) * .058, -.0605), BLACK, font=SANS, depth=0, fine=1, res=1)
    k.text("ABERNETHY SCALE CO.", .0055, (0, .347, -.0605), BLACK, font=SANS, depth=0, fine=1, res=1)
    k.box((.004, .080, .0015), (.006, .405, -.059), PAINT.of("c0221a"), (0, 0, -9), bevel=0, fine=2)
    k.cyl(.007, .006, (0, .375, -.059), BRASS, (90, 0, 0), 10, fine=1)
    k.pop()
    # boxes of worms, a jar of floats, a till tin, a thermos
    for i in range(3):
        k.push((.43, top + .001 + i * .058, .06), (0, (4, -7, 11)[i], 0))
        q = (PAINT.of("d8a81c"), PAINT.of("2a7a44"), PAINT.of("d8a81c"))[i]
        k.lathe([(.050, 0), (.056, .004), (.060, .046), (.063, .047), (.063, .056), (0, .057)], mat=q, sides=16)
        k.text(("CRAWLERS", "SHRIMP", "CRAWLERS")[i], .012, (0, .020, .0600), PAINT.of("f4efe2"), font=HEAVY, depth=.001, fine=1, res=1, width=.07)
        k.pop()
    k.lathe([(.052, 0), (.055, .006), (.055, .105), (.046, .118), (.046, .128)], (.57, top, .10), Mat("chrome", "dfeae6", glass=True), sides=18)
    k.lathe([(.049, .124), (.050, .126), (.050, .142), (0, .144)], (.57, top, .10), PAINT.of("8a2a1c"), sides=18, fine=2)
    for i in range((13, 6, 0)[k.lod]):
        k.ball(.0125, (.57 + k.r.uniform(-.036, .036), top + .014 + (i // 5) * .026, .10 + k.r.uniform(-.036, .036)), Mat("plastic", ("c81e12", "f0efe8", "e8b83a", "2a7a44")[i % 4]), 7)
    k.box((.19, .075, .13), (.56, top + .038, -.12), PAINT.of("3a4a40"), bevel=.006)
    k.box((.194, .012, .134), (.56, top + .070, -.12), PAINT.of("46584c"), bevel=.004, fine=2)
    k.tube([(.53, top + .076, -.12), (.53, top + .092, -.12), (.59, top + .092, -.12), (.59, top + .076, -.12)], .003, CHROME, 5, fine=2)
    k.text("MONEY", .018, (.56, top + .034, -.0545), PAINT.of("e8e0c4"), font=HAND, depth=0, fine=1, res=1)
    # dip net, line, a knife stuck in the counter
    k.push((-.02, top, .15))
    for i in range(2):
        k.lathe([(.034, 0), (.036, .003), (.022, .006), (.022, .022), (.036, .025), (.034, .028)], (i * .085 - .02, 0, 0), PLASTIC.of("2a2a2c"), sides=16)
        k.lathe([(.0225, .006), (.030, .008), (.030, .020), (.0225, .022)], (i * .085 - .02, 0, 0), Mat("plastic", ("5ab0a4", "c8d83a")[i]), sides=16, fine=2)
    k.pop()
    # the rack behind: two rails and what leans in it
    for y in (.45, 1.25):
        k.box((1.20, .045, .040), (0, y, -.275), RAW, bevel=.004)
        for i in range(6):
            k.tube([(-.50 + i * .2, y + .02, -.296), (-.50 + i * .2 - .014, y + .02, -.318), (-.50 + i * .2, y + .02, -.334), (-.50 + i * .2 + .014, y + .02, -.318)], .003, CHROME, 5, fine=1)
    for s in (-1, 1):
        k.box((.045, 1.32, .035), (s * .56, .66, -.262), RAW, bevel=.004)
    for i in range((5, 4, 3)[k.lod]):
        if i == 2 and n == 1:
            continue
        lean = k.push((-.44 + i * .215, .14, -.318), (0, 180 + k.r.uniform(-50, 50), k.r.uniform(-1.6, 1.6)))
        was, k.lod = k.lod, min(k.lod + 1, 2)         # nobody holds these: the plain ones
        rod(k, i % 3)
        k.lod = was
        k.pop()
    k.push((.68, .0, -.20))                           # a dip net
    k.tube([(0, .05, 0), (0, 1.12, 0)], .011, Mat("chrome", "a8b0b4"), 8)
    ring_ = [(math.cos(a) * .15, 1.33 + math.sin(a) * .21, 0) for a in [TAU * q / 18 for q in range(18)]]
    k.tube(ring_, .007, Mat("chrome", "a8b0b4"), 6, close=True)
    for i in range((7, 0, 0)[k.lod]):
        x = -.12 + i * .04
        y = .21 * math.sqrt(max(1 - (x / .15) ** 2, 0))
        k.tube([(x, 1.33 + y, 0), (x * .7, 1.30, -.10), (x, 1.33 - y, 0)], .0013, FABRIC.of("3a6a4a"), 3)
    for i in range((8, 0, 0)[k.lod]):
        y = -.17 + i * .048
        x = .15 * math.sqrt(max(1 - (y / .21) ** 2, 0))
        k.tube([(-x, 1.33 + y, 0), (0, 1.33 + y * .7 - .02, -.10), (x, 1.33 + y, 0)], .0013, FABRIC.of("3a6a4a"), 3)
    k.pop()


def herring_bare(k):
    """One of many: no hook, no jaw."""
    l = .28
    body(k, l, [[.004, .010, .010, .016], [.12, .036, .052, .064], [.28, .044, .074, .096], [.64, .032, .056, .076], [.87, .010, .030, .032]], "skin_herring")
    eyes(k, l, HERRING, (.055, -.006), .019 * l, "skin_eye_silver")
    tail(k, l, (.865, -.030, .032), .130, .150, "skin_fin_silver", .55)


@model("fishing", "dock_pump", 2)
def dock_pump(k, n):
    """Gas for boats: .62 x 1.5 x .42, one stands at +z."""
    red, white = (PAINT.of("a8241a"), PAINT.of("1f5a7a"))[n], PAINT.of("e6e6de")
    k.box((.62, .05, .42), (0, .025, 0), PAINT.of("3a3c3e"), bevel=.006)
    for s in (-1, 1):
        for q in (-1, 1):
            k.bolt((s * .27, .052, q * .17), .012, STEEL, fine=1)
    k.box((.54, 1.10, .33), (0, .60, 0), white, bevel=.020)
    k.box((.50, .44, .008), (0, .32, .166), white.shade(.92), bevel=.004)
    for i in range(6):
        k.box((.34, .012, .006), (0, .20 + i * .024, .170), BLACK, bevel=0, fine=2)
    k.cyl(.011, .010, (.20, .48, .172), CHROME, (90, 0, 0), 10, fine=1)
    k.box((.545, .050, .336), (0, .80, 0), red, bevel=.003)
    k.box((.61, .29, .41), (0, 1.335, 0), red, bevel=.030)
    k.box((.54, .20, .012), (0, 1.335, .206), glow("f2ede0", .5), bevel=.004)
    k.text(("HARBOR FUEL", "TIDEWATER")[n], .060, (0, 1.335, .213), red.shade(.9), font=HEAVY, depth=.003, width=.49)
    k.text("MARINE GRADE  NO ETHANOL", .017, (0, 1.272, .213), BLACK, font=SANS, depth=.001, fine=1, res=1)
    k.box((.42, .23, .012), (0, 1.045, .168), PAINT.of("2a2c2e"), bevel=.006)      # what it counts
    for i, (a, b) in enumerate((("$", "42.18"), ("GAL", "9.374"))):
        y = 1.095 - i * .080
        k.box((.26, .058, .004), (.05, y, .176), Mat("plastic", "9aa88a", wear=0), bevel=0)
        k.text(b, .034, (.165, y - .010, .179), Mat("plastic", "1a221a"), font="C:/Windows/Fonts/consolab.ttf", depth=0, align="RIGHT", fine=2, res=1)
        k.text(a, .018, (-.145, y - .009, .1755), PAINT.of("e6e6de"), font=SANS, depth=0, fine=1, res=1)
    for i in range(3):
        k.box((.075, .042, .014), (-.13 + i * .10, .895, .170), PAINT.of(("2a7a44", "d8a81c", "a8241a")[i]), bevel=.005)
        k.text(("87", "91", "STOP")[i], .014, (-.13 + i * .10, .888, .178), WHITE, font=SANS, depth=0, fine=1, res=1)
    k.box((.085, .055, .010), (.195, .895, .170), PAINT.of("2a2c2e"), bevel=.003)      # a slot for cards
    k.box((.055, .005, .003), (.195, .900, .1755), glow("4ad06a", 1.0), bevel=0, fine=2)
    for i, (t, c, y) in enumerate((("NO SMOKING", "a8241a", .725), ("DO NOT TOP OFF. THE OTTERS ARE TIRED OF IT.", "26282a", .690), ("PAY AT THE BAIT STAND AFTER 6", "26282a", .663))):
        k.text(t, (.026, .0115, .0115)[i], (0, y, .1655), PAINT.of(c), font=(HEAVY, SANS, SANS)[i], depth=.0004, fine=1 + (i == 0), res=1)
    # the nozzle in its boot, and the hose in loops on a hook
    black = RUBBER.of("1a1a1b")
    k.box((.022, .24, .13), (.281, 1.00, .02), PAINT.of("2a2c2e"), bevel=.006)
    k.push((.312, 1.03, .03), (-28, 0, 0))
    k.box((.030, .050, .150), (0, 0, 0), red.shade(1.1), bevel=.008)
    k.tube([(0, .010, .070), (0, .008, .120), (0, -.040, .175)], .0095, STEEL, 8)
    k.tube([(0, -.020, -.050), (0, -.065, -.020), (0, -.060, .040), (0, -.022, .055)], .0055, CHROME, 6)
    k.box((.012, .010, .075), (0, -.040, .005), PAINT.of("2a2c2e"), (12, 0, 0), bevel=.003, fine=2)
    k.pop()
    path = [(.312, 1.01, -.055)]
    for i in range(33):
        a = math.pi / 2 - i / 32 * TAU * 1.94
        path.append((.306 + .030 * i / 32, .53 + math.sin(a) * .26, math.cos(a) * .165))
    path += [(.33, .24, .06), (.300, .22, .02), (.262, .24, 0)]
    k.tube(path, .0135, black, 8)
    k.tube([(.26, .80, 0), (.35, .80, 0), (.355, .83, 0)], .008, STEEL, 6)
    # a fire extinguisher on its bracket
    k.push((-.345, .10, .02))
    k.lathe([(0, 0), (.060, .002), (.066, .014), (.066, .335), (.050, .385), (.022, .402), (.018, .420)], mat=PAINT.of("b81e14"), sides=20)
    k.lathe([(.0665, .14), (.0670, .141), (.0670, .27), (.0665, .271)], mat=PAPER.of("ece8dc"), sides=20, fine=2)
    k.text("FIRE", .026, (0, .215, .0672), PAINT.of("b81e14"), font=HEAVY, depth=.0006, fine=1, res=1)
    k.lathe([(.0672, .100), (.071, .102), (.071, .122), (.0672, .124)], mat=STEEL, sides=16, fine=1)
    k.box((.022, .030, .090), (0, .435, .012), PAINT.of("2a2c2e"), bevel=.004)
    k.box((.016, .010, .110), (0, .462, .020), CHROME, (-10, 0, 0), bevel=.003)
    k.cyl(.013, .008, (0, .432, .060), Mat("ceramic", "e8e8e0"), (90, 0, 0), 12, fine=1)
    k.tube([(0, .430, -.030), (-.02, .42, -.075), (-.035, .30, -.082), (-.035, .14, -.080)], .008, black, 6)
    k.pop()
    k.box((.022, .10, .10), (-.274, .30, .02), STEEL, bevel=.002)
    # a mooring ring, a rag, and what gulls think of it
    k.tube([(math.cos(a) * .04, .14 + math.sin(a) * .04, -.176) for a in [TAU * q / 12 for q in range(12)]], .006, STEEL, 6, close=True, fine=2)
    k.push((-.10, 1.482, .06))
    k.sheet(.17, .13, lambda u, v: .006 + .006 * math.sin(u * 4 + v * 3), mat=FABRIC.of(("8a5a4a", "6a7a86")[n]), nx=8, nz=6, fine=2)
    k.pop()
    for i in range((6, 0, 0)[k.lod]):
        k.lathe([(.004 + .010 * k.r.random(), 0), (.002, .0016)], (k.r.uniform(-.02, .27), 1.4801, k.r.uniform(-.15, .15)), Mat("ceramic", "eeeee6"), sides=8, squash=(1, k.r.uniform(.6, 1.8)))


# ------------------------------------------------------------------------------------------------- what a dock is made of
@model("fishing", "dock_side", 4)
def dock_side(k, n):
    """3 m of a float's edge: the walked on top is y 0, the edge x along, +z out over the water. A timber along the top on blocks,
    a fender board, tubs that carry it, what grows there. 1 has a tire, 2 a cleat with somebody's line, 3 a new board."""
    q = k.r
    old = [WOOD.of("6a5f50", wear=.9), WOOD.of("5f574c", wear=.9), WOOD.of("6f6658", wear=.9), WOOD.of("645a4c", wear=.9)][n]
    for i in range(4):                                       # planks that end here, none quite alike
        k.box((.74, .032, .12), (-1.125 + i * .75, .002, -.055 + q.uniform(-.008, .012)), old.shade(q.uniform(.85, 1.2)), bevel=.004)
    for x in (-1.2, 0, 1.2):                                 # the rail and what holds it off the deck
        k.box((.30, .075, .125), (x, .055, -.09), old.shade(.8), bevel=.006)
        k.bolt((x, .222, -.09), .013, ZINC)
    k.box((3.0, .125, .125), (0, .155, -.09), (old if n != 3 else RAW.of("b08a58")).shade(1.05), bevel=.012)
    k.box((3.0, .20, .050), (0, -.115, .028), old.shade(.92), bevel=.008)
    k.box((3.0, .045, .075), (0, -.115, .070), Mat("rubber", "1b1d1f"), bevel=.018)
    for i in range(7):
        k.bolt((-1.35 + i * .45, -.055, .055), .009, ZINC, (90, 0, 0))
    for s in (-1, 1):                                        # the tubs, plastic, ribbed
        k.box((1.38, .30, .10), (s * .75, -.37, -.045), PLASTIC.of("23272a"), bevel=.03)
        for i in range(6):
            k.box((.045, .27, .02), (s * .75 + (i - 2.5) * .21, -.37, .012), PLASTIC.of("2c3134"), bevel=.008, fine=1)
    k.box((.10, .32, .014), (0, -.24, .062), Mat("rust", "8a7a6a"), bevel=.003)
    green = Mat("fabric", "2c4420", wear=0)
    k.box((2.96, .055, .012), (0, -.385, .024), green, bevel=0, fine=1)
    for i in range((44, 16, 0)[k.lod]):                      # weed at the water, mussels under the board
        x, l = q.uniform(-1.45, 1.45), q.uniform(.05, .15)
        k.add([(x - .02, -.37, .032), (x + .02, -.37, .032), (x + q.uniform(-.03, .03), -.37 - l, .055)], [(0, 2, 1), (0, 1, 2)], Mat("leaf", ("3a5a24", "4a5a1e", "2f4a2a")[i % 3], wear=0))
    for i in range((40, 0, 0)[k.lod]):
        x = -.4 + q.gauss(0, .5) if n % 2 else .7 + q.gauss(0, .35)
        k.ball(1, (max(min(x, 1.45), -1.45), -.255 - q.uniform(0, .10), .040), Mat("ceramic", ("22262e", "2c3038", "1a1c22")[i % 3]), 6, squash=(.012, .021, .010), turn=(0, 0, q.uniform(-50, 50)))
    if n == 1:
        k.lathe([(.17, -.075), (.27, -.080), (.315, -.050), (.32, 0), (.315, .050), (.27, .080), (.17, .075), (.20, .050), (.215, 0), (.20, -.050), (.17, -.075)], (.55, -.16, .165), RUBBER, (90, 0, 0), sides=28)
        for i in range((22, 11, 0)[k.lod]):
            a = TAU * i / (22, 11, 1)[k.lod]
            k.box((.030, .020, .13), (.55 + math.cos(a) * .318, -.16 + math.sin(a) * .318, .165), RUBBER, (0, 0, math.degrees(a) + 90), bevel=.004)
        for s in (-1, 1):
            k.tube([(.55 + s * .09, .10, .165), (.55 + s * .10, .20, .06), (.55 + s * .08, .225, -.09), (.55 + s * .08, .10, -.16)], .011, FABRIC.of("b8a888"), 7)
    elif n == 2:
        for s in (-1, 1):
            k.box((.035, .055, .06), (.5 + s * .055, .245, -.09), ZINC, bevel=.006)
        k.tube([(.30, .285, -.09), (.38, .278, -.09), (.62, .278, -.09), (.70, .285, -.09)], [.012, .019, .019, .012], ZINC, 10)
        rope = FABRIC.of("3a6a9a")
        k.tube([(.44, .25, -.05), (.60, .30, -.13), (.40, .305, -.05), (.61, .312, -.12), (.42, .27, -.13), (.36, .22, -.02), (.30, .02, .10), (.20, -.45, .16)], .010, rope, 7)
        for i in range(5):
            r = .15 - i * .024
            k.tube([(.05 + math.cos(a) * r, .030 + .001 * i, -.33 + math.sin(a) * r) for a in [TAU * j / 18 for j in range(18)]], .010, rope.shade(.9 + i * .05), 6, close=True, fine=1)
    elif n == 3:
        k.cyl(.075, .30, (-.7, -.10, .135), Mat("vinyl", "d8d8d2"), sides=16, bevel=.03)
        for y in (.05, -.25):
            k.ball(.075, (-.7, y, .135), Mat("vinyl", "d8d8d2"), 14, squash=(1, .5, 1))
        k.tube([(-.7, .08, .135), (-.7, .18, .02), (-.7, .225, -.09)], .008, FABRIC.of("d0c8b0"), 6)
        for i in range(6):                                   # gulls were here
            k.cyl(q.uniform(.012, .03), .002, (q.uniform(-1.3, 1.3), .2185, -.09 + q.uniform(-.03, .03)), Mat("paper", "dcdcd4", wear=0), sides=8, fine=1)


@model("fishing", "gangway", 2)
def gangway(k, n):
    """1.55 m of an aluminum gangway, 1.42 wide, along x, its deck at y 0. 0 plain, 1 with a life ring or a notice on it."""
    al = STEEL.of("a9b0b2")
    l = 1.55
    for s in (-1, 1):
        z = s * .75
        k.box((l, .13, .055), (0, -.065, z), al.shade(.92), bevel=.006)
        k.cyl(.025, l, (0, 1.0, z), al, (0, 0, 90), sides=12)
        k.cyl(.017, l, (0, .52, z), al, (0, 0, 90), sides=10)
        k.cyl(.021, 1.0, (-l / 2 + .03, .50, z), al, sides=10)
        a = math.degrees(math.atan2(.96, l - .06))
        k.cyl(.013, math.hypot(.96, l - .06), (.03, .49, z), al.shade(.9), (0, 0, 90 - a if s > 0 else a - 90), sides=8)
        k.box((l, .10, .012), (0, .06, s * .712), al, bevel=.002)
        for y in (.04, .52, .97):
            k.box((.065, .055, .010), (-l / 2 + .045, y, s * .775), al.shade(1.08), bevel=.003, fine=1)
            k.bolt((-l / 2 + .045, y, s * .782), .007, ZINC, (90 * s, 0, 0))
    k.box((l, .020, 1.40), (0, -.022, 0), al.shade(.55), bevel=0)
    m = (15, 8, 5)[k.lod]
    for i in range(m):                                       # planks of metal with a tread on them
        k.box((l / m - .010, .016, 1.40), (-l / 2 + l / m * (i + .5), -.006, 0), al.shade(.80 + .06 * (i % 3)), bevel=.003)
    for i in range(5):
        k.box((.030, .022, 1.36), (-l / 2 + .16 + i * .31, .008, 0), Mat("grip", "3a3d3e"), bevel=.004, fine=2)
    for x in (-.5, .3):
        k.box((.06, .09, 1.44), (x, -.085, 0), al.shade(.75), bevel=.004, fine=1)
    if n == 1:
        k.box((.44, .30, .010), (.05, .76, .775), WHITE, bevel=.003)
        k.box((.44, .07, .003), (.05, .875, .7815), PAINT.of("1f5a7a", wear=0), bevel=0)
        k.text("PORT HALLOWAY", .034, (.05, .876, .784), WHITE, font=SANS, depth=0, fine=1)
        k.text("STEEP AT\nLOW TIDE", .058, (.05, .735, .782), BLACK, font=HEAVY, depth=0, fine=1)


@model("fishing", "gangway_foot", 1)
def gangway_foot(k, n):
    """Where it rolls back and forth on the float: rollers and a hinged plate, off to +x."""
    al = STEEL.of("a9b0b2")
    k.push((0, 0, 0), (0, 0, -7))
    k.box((.56, .012, 1.36), (.28, .0, 0), al.shade(.85), bevel=.003)
    for i in range(9):
        k.box((.44, .006, .022), (.28, .008, (i - 4) * .145), Mat("vinyl", "d8b020"), bevel=.001, fine=1)
    k.pop()
    k.cyl(.016, 1.40, (0, -.005, 0), ZINC, (90, 0, 0), sides=10)
    for s in (-1, 1):
        k.cyl(.065, .06, (-.10, -.145, s * .62), PLASTIC.of("d8d4c8"), (90, 0, 0), sides=18, bevel=.008)
        k.box((.05, .16, .012), (-.10, -.09, s * .665), ZINC, bevel=.003)
