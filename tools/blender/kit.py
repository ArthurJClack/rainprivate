"""What the models are built from. Runs inside Blender (it uses its ray caster and its letters), but keeps its own geometry,
in the game's axes: x right, y up, z toward whoever looks at the front. Meters, colors linear unless given as hex.

    def bench(k):
        k.box((1.8, 0.04, 0.12), (0, 0.45, 0), WOOD.of("8a5a33"))

A model function runs once per detail level (k.lod 0, 1, 2): round things get fewer sides, bevels go, and anything drawn
with fine=1 is left out from level 1 on, fine=2 from level 2 on. finish() works out normals, how much light reaches each
corner, and writes the .glb. Every vertex says which surface it wears: UV2.x = layer of the `kit` set + how worn its edge is
(0..0.5), or 64 + the layer of the `prints` set + how glossy (0..0.5); UV2.y = how brightly it shines. COLOR = tint, alpha = light.
"""
import gzip
import json
import math
import os
import random
import struct

import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
with open(os.path.join(ROOT, "tools", "blender", "prints.json"), encoding="utf-8") as _f:
    PRINTS = json.load(_f)
LAYERS = ["paint", "steel", "cast", "rust", "chrome", "plastic", "rubber", "wood", "rawwood", "fabric", "leather", "concrete", "cardboard", "paper",
          "ceramic", "grip", "bag", "carpet", "galvanized", "crust", "leaf", "plate", "knit", "vinyl", "flesh", "stone", "foam", "tile"]
WEAR = {"paint": 0.7, "wood": 0.5, "rawwood": 0.35, "steel": 0.4, "cast": 0.5, "leather": 0.5, "cardboard": 0.5, "plastic": 0.25, "vinyl": 0.4, "grip": 0.3, "concrete": 0.4}
ROLES = ("a", "b", "cloth", "wood")         # colors a room picks for itself (src/interiors/plan.gd); also glass, and ink: a print without its white


def lin(c):
    """'8a5a33' or an sRGB triple 0..1 -> linear."""
    if isinstance(c, str):
        c = [int(c.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)]
        return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)
    return tuple(c)


class Mat:
    __slots__ = ("layer", "color", "role", "glow", "scale", "wear", "glass", "tint")

    def __init__(self, layer, color=(1, 1, 1), role="", glow=0.0, scale=1.0, wear=None, glass=False):
        self.layer = LAYERS.index(layer) if isinstance(layer, str) else layer
        self.color, self.role, self.glow, self.scale, self.glass = lin(color), role, glow, scale, glass
        self.tint = None                   # corner -> color, for coats that run from one color into another
        self.wear = wear if wear is not None else WEAR.get(layer, 0.0) if isinstance(layer, str) else 0.0

    def of(self, color=None, **kw):
        m = Mat(self.layer, self.color if color is None else color, self.role, self.glow, self.scale, self.wear, self.glass)
        m.tint = self.tint if color is None else None
        for a, v in kw.items():
            setattr(m, a, v)
        return m

    def shade(self, f):
        return self.of(tuple(min(c * f, 1.0) for c in self.color))


PAINT, STEEL, CAST, RUST, CHROME = Mat("paint"), Mat("steel", "b4b6b8"), Mat("cast", "2a2b2d"), Mat("rust"), Mat("chrome", "d9dbdd")
PLASTIC, RUBBER, WOOD, RAW, FABRIC = Mat("plastic", "26272a"), Mat("rubber", "1d1d1e"), Mat("wood", "8a5a33"), Mat("rawwood", "a08a6c"), Mat("fabric")
LEATHER, CONCRETE, CARD, PAPER, CERAMIC = Mat("leather"), Mat("concrete", "a9a69e"), Mat("cardboard", "b98f5f"), Mat("paper", "efeadc"), Mat("ceramic", "eeeee8")
GRIP, BAG, CARPET, ZINC, CRUST = Mat("grip", "1c1d1f"), Mat("bag", "17181a"), Mat("carpet"), Mat("galvanized", "aab0b3"), Mat("crust")
LEAF, PLATE, KNIT, VINYL, FLESH = Mat("leaf", "4d7a3a"), Mat("plate", "9a9da0"), Mat("knit"), Mat("vinyl"), Mat("flesh")
STONE, FOAM = Mat("stone", "cfcabd"), Mat("foam", "d8c98a")
TILE = Mat("tile", "e4e0d6")
GLASS = Mat("chrome", "dfeae6", glass=True)
A, B, CLOTH, ROOMWOOD = PAINT.of("ffffff", role="a"), PAINT.of("ffffff", role="b"), FABRIC.of("ffffff", role="cloth"), WOOD.of("ffffff", role="wood")


def glow(color, power=2.0):
    return Mat("plastic", color, glow=power, wear=0)


def has(name):
    return name in PRINTS


class Kit:
    def __init__(self, name, lod=0, seed=None):
        self.name, self.lod = name, lod
        self.r = random.Random(seed if seed is not None else name)
        self.m = [Matrix.Identity(4)]
        self.v, self.f = [], []            # corners; faces: (corner numbers, uv per corner, Mat, edge 0/1, part, print or None)
        self.part = 0
        self.floor = True                  # it stands on something that keeps light off its underside
        self.parts_angle = {}

    # -------------------------------------------------------------------------------------------------------- placing
    def push(self, at=(0, 0, 0), turn=(0, 0, 0), size=1.0):
        s = size if isinstance(size, (tuple, list)) else (size, size, size)
        self.m.append(self.m[-1] @ self._mat(at, turn) @ Matrix.Diagonal((*s, 1.0)))
        return self

    def pop(self):
        self.m.pop()

    def __enter__(self):
        return self

    def __exit__(self, *a):
        self.pop()

    @staticmethod
    def _mat(at, turn):
        """Turns in degrees: about y, then x, then z, like a head: yaw, pitch, roll."""
        t = Matrix.Translation(Vector(at))
        if turn == (0, 0, 0):
            return t
        rx, ry, rz = (math.radians(x) for x in turn)
        return t @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(rz, 4, "Z")

    def skip(self, fine):
        return fine and self.lod >= fine

    def sides(self, n, least=5):
        """How many sides something round with n gets at this distance."""
        return max(int(round(n * (1.0, 0.5, 0.28)[self.lod])), min(least, n))

    # ----------------------------------------------------------------------------------------------------- putting down
    def add(self, verts, faces, mat, uvs=None, edges=None, at=(0, 0, 0), turn=(0, 0, 0), angle=38.0, prints=None, outward=False, closed=False):
        """uvs: per face a list of (u, v) in meters, or None to lay the surface on from the closest side."""
        self.part += 1
        self.parts_angle[self.part] = math.cos(math.radians(angle))
        world = self.m[-1] @ self._mat(at, turn)
        flip = world.determinant() < 0
        pts = [Vector(p) for p in verts]
        base = len(self.v)
        self.v += [world @ p for p in pts]
        mid = sum(pts, Vector()) / max(len(pts), 1)
        lo = [min(p[i] for p in pts) for i in range(3)]
        ext = [max(p[i] for p in pts) - lo[i] for i in range(3)]
        long = ext.index(max(ext))
        off = (self.r.random() * 3, self.r.random() * 3)
        s = 1.0 / mat.scale
        if closed:                         # turned inside out: the volume it holds comes out negative
            vol = 0.0
            for f in faces:
                for i in range(1, len(f) - 1):
                    vol += (pts[f[0]] - mid).dot((pts[f[i]] - mid).cross(pts[f[i + 1]] - mid))
            if vol < 0:
                faces = [tuple(reversed(f)) for f in faces]
                uvs = [list(reversed(u)) if u else None for u in uvs] if uvs is not None else None
        for n, f in enumerate(faces):
            f = list(f)
            a, b, c = pts[f[0]], pts[f[1]], pts[f[2]]
            nn = _newell([pts[i] for i in f])
            if nn.length_squared < 1e-20:
                continue
            uv = list(uvs[n]) if uvs is not None and uvs[n] is not None else None
            if outward and nn.dot(sum((pts[i] for i in f), Vector()) / len(f) - mid) < 0:
                f.reverse()
                nn.negate()
                if uv:
                    uv.reverse()
            pr = prints[n] if prints is not None else None
            if uv is None:
                ax = max(range(3), key=lambda i: abs(nn[i]))
                rest = [i for i in range(3) if i != ax]
                u, w = (rest[0], rest[1]) if rest[0] == long or (rest[1] != long and rest[0] < rest[1]) else (rest[1], rest[0])
                uv = [(pts[i][u] * s + off[0], pts[i][w] * s + off[1]) for i in f]
            elif pr is None:
                uv = [(p[0] * s + off[0], p[1] * s + off[1]) for p in uv]
            if flip:
                f.reverse()
                uv.reverse()
            self.f.append(([base + i for i in f], uv, mat, 1 if edges is not None and edges[n] else 0, self.part, pr))

    # ------------------------------------------------------------------------------------------------------------ boxes
    def box(self, size, at=(0, 0, 0), mat=PAINT, turn=(0, 0, 0), bevel=None, fine=0, taper=None, prints=None, foot=False):
        """bevel in m (None: a little). taper: (x, z) how much smaller the top is, 0..1. foot: at is the middle of its underside.
        prints: {'f': name, 'k', 'l', 'r', 't', 'b'} puts prints on its sides, (name, crop) only a part of one."""
        if self.skip(fine):
            return
        hx, hy, hz = (s / 2 for s in size)
        if foot:
            at = (at[0], at[1] + hy, at[2]) if turn == (0, 0, 0) else at
        small = min(size)
        if bevel is None:
            bevel = min(0.004, small * 0.22)
        c = min(bevel, small * 0.48)
        if self.lod == 1 and c < 0.012 or self.lod == 2:
            c = 0.0
        tx, tz = taper or (0, 0)

        def p(sx, sy, sz, ix=0, iy=0, iz=0):
            x, y, z = sx * (hx - c * ix), sy * (hy - c * iy), sz * (hz - c * iz)
            t = (y + hy) / (2 * hy)
            return x * (1 - tx * t), y, z * (1 - tz * t)

        if c <= 0:
            v = [p(sx, sy, sz) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
            f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
            sides = "lrbtkf"
            e = [0] * 6
        else:
            v, idx = [], {}
            for sx in (-1, 1):
                for sy in (-1, 1):
                    for sz in (-1, 1):
                        for k, ins in enumerate(((0, 1, 1), (1, 0, 1), (1, 1, 0))):
                            idx[(sx, sy, sz, k)] = len(v)
                            v.append(p(sx, sy, sz, *ins))
            f, e = [], []
            I = lambda *a: idx[a]
            f += [[I(-1, a, b, 0) for a, b in ((-1, -1), (-1, 1), (1, 1), (1, -1))], [I(1, a, b, 0) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]]
            f += [[I(a, -1, b, 1) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [I(a, 1, b, 1) for a, b in ((-1, -1), (-1, 1), (1, 1), (1, -1))]]
            f += [[I(a, b, -1, 2) for a, b in ((-1, -1), (-1, 1), (1, 1), (1, -1))], [I(a, b, 1, 2) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]]
            sides = "lrbtkf"
            e = [0] * 6
            for a in (-1, 1):
                for b in (-1, 1):
                    f.append([I(a, b, -1, 0), I(a, b, 1, 0), I(a, b, 1, 1), I(a, b, -1, 1)])
                    f.append([I(a, -1, b, 0), I(a, 1, b, 0), I(a, 1, b, 2), I(a, -1, b, 2)])
                    f.append([I(-1, a, b, 1), I(1, a, b, 1), I(1, a, b, 2), I(-1, a, b, 2)])
                    for d in (-1, 1):
                        f.append([I(a, b, d, 0), I(a, b, d, 1), I(a, b, d, 2)])
            e += [1] * (len(f) - 6)
        uvs = prs = None
        if prints:
            uvs, prs = [None] * len(f), [None] * len(f)
            for n, s in enumerate(sides):
                name = prints.get(s)
                cr = (0, 0, 1, 1)
                if isinstance(name, tuple):
                    name, cr = name
                if name:
                    prs[n] = name
                    uvs[n] = []
                    for i in f[n]:
                        x, y, z = v[i]
                        x, y, z = x / hx / 2 + 0.5, y / hy / 2 + 0.5, z / hz / 2 + 0.5
                        a, b = {"f": (x, y), "k": (1 - x, y), "r": (1 - z, y), "l": (z, y), "t": (x, 1 - z), "b": (x, z)}[s]
                        uvs[n].append((cr[0] + (cr[2] - cr[0]) * a, cr[1] + (cr[3] - cr[1]) * b))
        self.add(v, f, mat, uvs, e, at, turn, prints=prs, outward=c > 0)

    def pane(self, w, h, at=(0, 0, 0), name=None, turn=(0, 0, 0), mat=None, fine=0, gloss=0.3, shine=0.0, crop=None, tint=(1, 1, 1), both=False):
        """Something flat with a print on it, facing +z. crop: (u0, v0, u1, v1) of the print, v up."""
        if self.skip(fine):
            return
        m = mat or Mat("paper", tint, "ink" if name and name.startswith("tag_") else "", glow=shine, wear=gloss)       # spray paint: only what isn't white
        u0, v0, u1, v1 = crop or (0, 0, 1, 1)
        v = [(-w / 2, -h / 2, 0), (w / 2, -h / 2, 0), (w / 2, h / 2, 0), (-w / 2, h / 2, 0)]
        uv = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
        f, uvs = [(0, 1, 2, 3)], [uv if name else None]
        if both:
            f.append((3, 2, 1, 0))
            uvs.append([(u0 + u1 - a, b) for a, b in uv[::-1]] if name else None)          # reads right from there too
        self.add(v, f, m, uvs, None, at, turn, prints=[name] * len(f) if name else None)

    # ------------------------------------------------------------------------------------------------------ round things
    def lathe(self, profile, at=(0, 0, 0), mat=PAINT, turn=(0, 0, 0), sides=20, fine=0, angle=38.0, arc=360.0, edges=(), print_band=None, squash=(1, 1), least=6):
        """profile: (radius, y) from the bottom outside to wherever it ends; outside is to the right going up. edges: numbers of the
        profile stretches that are worn edges. print_band: (stretch number, print, turns around, start)."""
        if self.skip(fine):
            return
        n = self.sides(sides, least)
        full = arc >= 359.9
        ring = n if full else n + 1
        v, rows = [], []
        for r, y in profile:
            if r < 1e-6:
                rows.append([len(v)])
                v.append((0, y, 0))
            else:
                rows.append(list(range(len(v), len(v) + ring)))
                for i in range(ring):
                    t = math.radians(arc) * i / n
                    v.append((math.sin(t) * r * squash[0], y, math.cos(t) * r * squash[1]))
        f, uvs, e, prs = [], [], [], []
        way = 0.0
        for k in range(len(profile) - 1):
            a, b = profile[k], profile[k + 1]
            l = math.hypot(b[0] - a[0], b[1] - a[1])
            rr = max(a[0], b[0])
            flat = abs(b[1] - a[1]) < 0.25 * l and l > 0.3 * rr
            band = print_band if print_band and print_band[0] == k else None
            for i in range(n):
                j = (i + 1) % ring if full else i + 1
                A0, B0 = rows[k], rows[k + 1]
                quad = []
                for row, ii, along in ((A0, i, way), (A0, j, way), (B0, j, way + l), (B0, i, way + l)):
                    vi = row[0] if len(row) == 1 else row[ii]
                    if vi in [q[0] for q in quad]:
                        continue
                    ang = (i + (1 if ii == j else 0)) / n
                    if band:
                        u = ((ang * arc / 360.0 + 0.5 + band[3]) % 1.0) * band[2]
                        if ii == j and u < 1e-6:
                            u = band[2]
                        quad.append((vi, (u, 0.0 if along == way else 1.0)))
                    elif flat:
                        quad.append((vi, (v[vi][0], v[vi][2])))
                    else:
                        quad.append((vi, (ang * 2 * math.pi * rr * arc / 360.0, along)))
                if len(quad) < 3:
                    continue
                f.append([q[0] for q in quad])
                uvs.append([q[1] for q in quad])
                e.append(1 if k in edges else 0)
                prs.append(band[1] if band else None)
            way += l
        self.add(v, f, mat, uvs, e, at, turn, angle, prs, closed=full)

    def cyl(self, r, h, at=(0, 0, 0), mat=PAINT, turn=(0, 0, 0), sides=16, bevel=None, fine=0, r2=None, open_=False, wrap=None, least=5, start=0.0):
        """at = the middle. r2 = radius at the top. wrap = a print around it. turn (90,0,0) lays it along z, (0,0,90) along x."""
        r2 = r if r2 is None else r2
        b = min(0.003, min(r, r2, h) * 0.2) if bevel is None else bevel
        if self.lod == 2 or (self.lod == 1 and b < 0.012):
            b = 0
        y0, y1 = -h / 2, h / 2
        if b > 0 and not open_:
            pr = [(0, y0), (r - b, y0), (r, y0 + b), (r2, y1 - b), (r2 - b, y1), (0, y1)]
            self.lathe(pr, at, mat, turn, sides, fine, edges=(1, 3), print_band=(2, wrap, 1.0, start) if wrap else None, least=least)
        elif open_:
            self.lathe([(r, y0), (r2, y1)], at, mat, turn, sides, fine, print_band=(0, wrap, 1.0, start) if wrap else None, least=least)
        else:
            self.lathe([(0, y0), (r, y0), (r2, y1), (0, y1)], at, mat, turn, sides, fine, print_band=(1, wrap, 1.0, start) if wrap else None, least=least)

    def ball(self, r, at=(0, 0, 0), mat=PAINT, sides=16, fine=0, squash=(1, 1, 1), turn=(0, 0, 0), half=False):
        n = max(self.sides(sides, 6) // 2, 3)
        pr = [(r * math.sin(math.pi * i / n) * 1.0, -r * math.cos(math.pi * i / n) * squash[1]) for i in range(n + 1)]
        if half:
            pr = [(r * math.sin(math.pi / 2 * i / n + math.pi / 2), r * math.sin(math.pi / 2 * i / n) * squash[1]) for i in range(n + 1)]
        pr = [(0 if a < 1e-6 else a, b) for a, b in pr]
        self.lathe(pr, at, mat, turn, sides, fine, angle=80, squash=(squash[0], squash[2]))

    def tube(self, path, r, mat=PAINT, sides=8, fine=0, caps=True, close=False, least=4, at=(0, 0, 0), turn=(0, 0, 0), flat=1.0):
        """A pipe, wire or rail along points. r may be one radius per point. flat < 1 makes a strap of it."""
        if self.skip(fine):
            return
        p = [Vector(q) for q in path]
        rs = list(r) if isinstance(r, (list, tuple)) else [r] * len(p)
        if len(rs) != len(p):
            rs = [rs[min(int(i * len(rs) / len(p)), len(rs) - 1)] for i in range(len(p))]
        if self.lod and len(p) > 4:                   # the points that matter least go
            big = max(max(q[e] for q in p) - min(q[e] for q in p) for e in range(3))
            keep = thinned(p, max(max(rs) * .5, big * (.006 if self.lod == 1 else .022)), close)
            p, rs = [p[i] for i in keep], [rs[i] for i in keep]
        n = self.sides(sides, least)
        v, f, uvs = [], [], []
        up, way, ways = None, 0.0, []
        m = len(p)
        for i in range(m):
            a = p[(i - 1) % m] if close or i > 0 else p[i]
            b = p[(i + 1) % m] if close or i < m - 1 else p[i]
            d = (b - a).normalized() if (b - a).length > 1e-9 else Vector((0, 1, 0))
            if up is None:
                up = Vector((0, 1, 0)) if abs(d.y) < 0.9 else Vector((1, 0, 0))
            side = d.cross(up).normalized()
            up = side.cross(d).normalized()
            k = 1.0                          # miter
            if 0 < i < m - 1 or close:
                c = (p[i] - a).normalized().dot(d)
                k = 1.0 / max(c, 0.5)
            for j in range(n):
                t = 2 * math.pi * (j + 0.5) / n
                v.append(p[i] + (side * math.cos(t) * k + up * math.sin(t) * flat) * rs[i])
            if i:
                way += (p[i] - p[i - 1]).length
            ways.append(way)
        total = way + ((p[0] - p[-1]).length if close else 0)
        for i in range(m if close else m - 1):
            i2 = (i + 1) % m
            w1 = ways[i2] if i2 else total
            for j in range(n):
                j2 = (j + 1) % n
                f.append((i * n + j, i2 * n + j, i2 * n + j2, i * n + j2))
                c0, c1 = 2 * math.pi * rs[i] * j / n, 2 * math.pi * rs[i] * (j + 1) / n
                uvs.append([(ways[i], c0), (w1, c0), (w1, c1), (ways[i], c1)])
        if caps and not close:
            f.append(tuple(range(n))[::1])
            f.append(tuple((m - 1) * n + j for j in range(n))[::-1])
            uvs += [None, None]
        # Which way round came out depends on the turn of the path: check one face against the pipe's own middle.
        q = f[0]
        nn = _newell([v[i] for i in q])
        if nn.dot(sum((v[i] for i in q), Vector()) / 4 - (p[0] + p[1 % m]) / 2) < 0:
            f = [tuple(reversed(x)) for x in f]
            uvs = [list(reversed(x)) if x else None for x in uvs]
        self.add(v, f, mat, uvs, None, at, turn, 50.0, closed=True)

    def arc(self, r, a0, a1, n=10, plane="xy", at=(0, 0, 0)):
        """Points for tube()."""
        out = []
        for i in range(n + 1):
            t = math.radians(a0 + (a1 - a0) * i / n)
            c, s = r * math.cos(t), r * math.sin(t)
            q = {"xy": (c, s, 0), "xz": (c, 0, s), "yz": (0, s, c), "zy": (0, s, c)}[plane]
            out.append((q[0] + at[0], q[1] + at[1], q[2] + at[2]))
        return out

    # ------------------------------------------------------------------------------------------------------- cut shapes
    def cut(self, outline, depth, at=(0, 0, 0), mat=PAINT, turn=(0, 0, 0), bevel=0.0, fine=0, name=None, holes=False):
        """A shape cut from a sheet: outline in x, y (any way round), `depth` thick around z = 0. name = a print on its front."""
        if self.skip(fine):
            return
        o = [Vector((x, y)) for x, y in outline]
        area = sum(o[i].x * o[(i + 1) % len(o)].y - o[(i + 1) % len(o)].x * o[i].y for i in range(len(o)))
        if area < 0:
            o.reverse()
        n = len(o)
        b = bevel if self.lod == 0 else 0.0
        h = depth / 2
        from mathutils.geometry import tessellate_polygon
        inner = o
        if b > 0:
            inner = []
            for i in range(n):
                a, c = (o[i] - o[i - 1]).normalized(), (o[(i + 1) % n] - o[i]).normalized()
                na, nc = Vector((-a.y, a.x)), Vector((-c.y, c.x))
                m = (na + nc)
                m = m / max(m.length_squared * 0.5, 0.35)
                inner.append(o[i] + m * b)
        tris = tessellate_polygon([[Vector((q.x, q.y, 0)) for q in inner]])
        lo = Vector((min(q.x for q in o), min(q.y for q in o)))
        hi = Vector((max(q.x for q in o), max(q.y for q in o)))
        v = [(q.x, q.y, h) for q in inner] + [(q.x, q.y, -h) for q in inner]
        f, uvs, e, prs = [], [], [], []
        for t in tris:
            t = list(t)
            a, c, d = (inner[i] for i in t)
            if (c - a).cross(d - a) < 0:
                t.reverse()
            f.append(t)
            uvs.append([((inner[i].x - lo.x) / (hi.x - lo.x), (inner[i].y - lo.y) / (hi.y - lo.y)) for i in t] if name else None)
            prs.append(name)
            e.append(0)
            f.append([n + i for i in reversed(t)])
            uvs.append(None)
            prs.append(None)
            e.append(0)
        rings = [(0, None)]
        if b > 0:
            v += [(q.x, q.y, h - b) for q in o] + [(q.x, q.y, -h + b) for q in o]
            bands = [(0, 2 * n, 1), (2 * n, 3 * n, 0), (3 * n, n, 1)]
        else:
            bands = [(0, n, 0)]
        way = [0.0]
        for i in range(n):
            way.append(way[-1] + (o[(i + 1) % n] - o[i]).length)
        for top, bot, worn in bands:
            for i in range(n):
                j = (i + 1) % n
                f.append([bot + i, bot + j, top + j, top + i])
                uvs.append([(way[i], 0), (way[i + 1], 0), (way[i + 1], depth), (way[i], depth)])
                prs.append(None)
                e.append(worn)
        self.add(v, f, mat, uvs, e, at, turn, 30.0, prs)

    def rounded(self, w, h, r, n=4):
        """An outline for cut()."""
        n = max(self.sides(n * 4) // 4, 1) if self.lod else n
        r = min(r, w / 2, h / 2)
        out = []
        for cx, cy, a in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
            for i in range(n + 1):
                t = math.radians(a + 90 * i / n)
                out.append((cx + r * math.cos(t), cy + r * math.sin(t)))
        return out

    def loft(self, rings, mat=PAINT, at=(0, 0, 0), turn=(0, 0, 0), fine=0, caps=True, angle=45.0, close=True):
        """Skins rings of as many points each, counterclockwise seen from where they go."""
        if self.skip(fine):
            return
        n = len(rings[0])
        v = [q for r in rings for q in r]
        f, uvs = [], []
        ways = [0.0]
        for k in range(1, len(rings)):
            ways.append(ways[-1] + (Vector(rings[k][0]) - Vector(rings[k - 1][0])).length)
        for k in range(len(rings) - 1):
            c = 0.0
            for i in range(n if close else n - 1):
                j = (i + 1) % n
                l = (Vector(rings[k][j]) - Vector(rings[k][i])).length
                f.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
                uvs.append([(c, ways[k]), (c + l, ways[k]), (c + l, ways[k + 1]), (c, ways[k + 1])])
                c += l
        if caps:
            f += [tuple(range(n))[::-1], tuple((len(rings) - 1) * n + i for i in range(n))]
            uvs += [None, None]
        self.add(v, f, mat, uvs, None, at, turn, angle, closed=close and caps)

    # ------------------------------------------------------------------------------------------------------- soft things
    def soft(self, size, at=(0, 0, 0), mat=FABRIC, turn=(0, 0, 0), puff=0.25, round_=0.3, rough=0.0, n=8, fine=0, sag=0.0, foot=False, wave=3.0, dent=None):
        """A cushion, a full bag, a loaf: a box with round edges that bulges. puff 0..1, round_ = share of the smallest side,
        rough = m of lumps, sag = m the middle of the top sinks. dent: function (x, y, z in -1..1) -> m to move inward."""
        if self.skip(fine):
            return
        g = max(int(round(n * (1.0, 0.6, 0.35)[self.lod])), 2)
        h = Vector(size) / 2
        if foot:
            at = (at[0], at[1] + h.y, at[2])
        rad = min(h) * 2 * round_
        seen, v, f, uvs = {}, [], [], []
        o = [self.r.uniform(0, 20) for _ in range(3)]

        def point(q):
            key = tuple(round(x, 5) for x in q)
            if key in seen:
                return seen[key]
            s = Vector((q[i] * h[i] for i in range(3)))
            core = Vector((max(-h[i] + rad, min(h[i] - rad, s[i])) for i in range(3)))
            d = s - core
            nn = d.normalized() if d.length > 1e-9 else Vector(q).normalized()
            w = core + nn * rad if d.length > 1e-9 else s
            bulge = puff * min(h) * 0.7
            mid = [1 - abs(x) ** 2.2 for x in q]
            out = Vector([0, 0, 0])
            for i in range(3):
                j, k = (i + 1) % 3, (i + 2) % 3
                if abs(q[i]) > 0.999:
                    out[i] += math.copysign(bulge * mid[j] * mid[k], q[i])
            w = w + out
            if rough:
                a = math.sin(w.x * wave * 9 + o[0] + 2.1 * math.sin(w.z * wave * 7 + o[1])) + math.sin(w.y * wave * 11 + o[2] + 1.7 * math.sin(w.x * wave * 8 + o[1]))
                a += 0.6 * math.sin((w.x + w.z) * wave * 21 + o[0]) + 0.6 * math.sin((w.y - w.z) * wave * 19 + o[2])
                w = w + nn * a * rough * 0.45
            if sag and q[1] > 0:
                w.y -= sag * mid[0] * mid[2] * q[1]
            if dent:
                w = w - nn * dent(*q)
            seen[key] = len(v)
            v.append(w)
            return seen[key]

        # Even steps would leave the round edge with one face: crowd the lines toward the edges.
        def spread(i):
            t = i / g * 2 - 1
            return math.copysign(1 - (1 - abs(t)) ** 1.35, t)
        line = [spread(i) for i in range(g + 1)]
        for ax in range(3):
            for s in (-1, 1):
                j, k = (ax + 1) % 3, (ax + 2) % 3
                for a in range(g):
                    for b in range(g):
                        quad = []
                        for da, db in ((0, 0), (1, 0), (1, 1), (0, 1)):
                            q = [0, 0, 0]
                            q[ax], q[j], q[k] = s, line[a + da], line[b + db]
                            quad.append(q)
                        if s < 0:
                            quad.reverse()
                        f.append([point(q) for q in quad])
                        uvs.append([((q[j] + 1) * h[j], (q[k] + 1) * h[k]) for q in quad])
        self.add(v, f, mat, uvs, None, at, turn, 75.0, closed=True)

    def sheet(self, w, d, height, at=(0, 0, 0), mat=FABRIC, turn=(0, 0, 0), nx=14, nz=10, fine=0, name=None, both=True, thick=0.0):
        """Cloth or paper lying over something: height(u, v) in -1..1 -> y."""
        if self.skip(fine):
            return
        nx, nz = (max(int(n * (1.0, 0.55, 0.3)[self.lod]), 1) for n in (nx, nz))
        v, f, uvs, prs = [], [], [], []
        for j in range(nz + 1):
            for i in range(nx + 1):
                a, b = i / nx * 2 - 1, j / nz * 2 - 1
                y = height(a, b)
                v.append((a * w / 2, y, b * d / 2) if not isinstance(y, tuple) else y)
        for j in range(nz):
            for i in range(nx):
                q = [j * (nx + 1) + i, (j + 1) * (nx + 1) + i, (j + 1) * (nx + 1) + i + 1, j * (nx + 1) + i + 1]
                t = [(i / nx, 1 - j / nz), (i / nx, 1 - (j + 1) / nz), ((i + 1) / nx, 1 - (j + 1) / nz), ((i + 1) / nx, 1 - j / nz)]
                f.append(q)
                uvs.append(t if name else [(x * w, y * d) for x, y in t])
                prs.append(name)
                if both:
                    f.append(q[::-1])
                    uvs.append((t if name else [(x * w, y * d) for x, y in t])[::-1])
                    prs.append(None)
        if name:
            uvs = [u if p else None for u, p in zip(uvs, prs)]
        self.add(v, f, mat, uvs, None, at, turn, 70.0, prs)

    # ----------------------------------------------------------------------------------------------------- small things
    def screw(self, at, r=0.006, mat=None, turn=(90, 0, 0), fine=1):
        self.lathe([(r, -r * 0.2), (r * 0.9, r * 0.35), (r * 0.45, r * 0.5), (0, r * 0.35)], at, mat or STEEL, turn, 8, fine)

    def bolt(self, at, r=0.01, mat=None, turn=(0, 0, 0), fine=1):
        m = mat or STEEL
        self.cyl(r * 1.7, r * 0.3, at, m, turn, 12, 0, fine)
        with self.push(at, turn):
            self.cyl(r, r * 1.1, (0, r * 0.6, 0), m, (0, 0, 0), 6, r * 0.15, fine, least=6)

    def text(self, s, high, at=(0, 0, 0), mat=PAINT, turn=(0, 0, 0), font="C:/Windows/Fonts/ariblk.ttf", depth=0.02, bevel=0.0, align="CENTER", fine=0, width=None, res=3):
        """Letters one can grab. high = how tall a capital is."""
        if self.skip(fine):
            return 0.0
        v, f, w = letters(s, font, depth, bevel if self.lod == 0 else 0.0, align, max(res - self.lod, 1) if self.lod < 2 else 0)
        k = high
        sx = k if width is None or w * k <= width else width / w
        self.add([(a * sx, b * k, c) for a, b, c in v], f, mat, None, None, at, turn, 30.0)
        return w * sx


def thinned(p, off, close=False):
    """Which points of a line it takes to stay within `off` of all of them."""
    if close:                                         # two halves, from the first point to the one farthest away
        far = max(range(len(p)), key=lambda i: (p[i] - p[0]).length)
        a = thinned(p[:far + 1], off)
        b = thinned(p[far:] + [p[0]], off)
        out = a + [far + i for i in b[1:-1]]
        return out if len(out) > 2 else list(range(0, len(p), max(len(p) // 4, 1)))
    if len(p) < 3:
        return list(range(len(p)))
    d = p[-1] - p[0]
    worst, at = 0.0, 0
    for i in range(1, len(p) - 1):
        q = p[i] - p[0]
        t = min(max(q.dot(d) / d.length_squared, 0.0), 1.0) if d.length_squared > 1e-12 else 0.0
        w = (q - d * t).length
        if w > worst:
            worst, at = w, i
    if worst <= off:
        return [0, len(p) - 1]
    return thinned(p[:at + 1], off) + [at + i for i in thinned(p[at:], off)[1:]]


def _newell(pts):
    n = Vector((0, 0, 0))
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        n.x += (a.y - b.y) * (a.z + b.z)
        n.y += (a.z - b.z) * (a.x + b.x)
        n.z += (a.x - b.x) * (a.y + b.y)
    return n


_letters = {}


def letters(s, font, depth, bevel, align, res):
    """A mesh of a word, capitals 1 tall, from Blender's text object: corners, faces, width."""
    key = (s, font, depth, bevel, align, res)
    if key in _letters:
        return _letters[key]
    import bpy
    c = bpy.data.curves.new("letters", "FONT")
    c.body, c.align_x, c.align_y = s, align, "CENTER"
    c.font = bpy.data.fonts.load(font, check_existing=True)
    c.resolution_u = res
    c.fill_mode = "BOTH" if depth else "FRONT"
    ob = bpy.data.objects.new("letters", c)
    bpy.context.scene.collection.objects.link(ob)
    c2 = bpy.data.curves.new("cap", "FONT")
    c2.body, c2.font = "H", c.font
    o2 = bpy.data.objects.new("cap", c2)
    bpy.context.scene.collection.objects.link(o2)
    bpy.context.view_layer.update()
    k = 1.0 / max(o2.dimensions.y, 1e-6)
    c.extrude, c.bevel_depth, c.bevel_resolution = depth / 2, bevel, 0
    c.size = k
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    import bmesh
    b = bmesh.new()
    b.from_mesh(me)
    bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5)
    b.verts.ensure_lookup_table()
    v = [tuple(p.co) for p in b.verts]
    f = [[p.index for p in q.verts] for q in b.faces]
    b.free()
    for o in (ob, o2):
        bpy.data.objects.remove(o)
    bpy.data.curves.remove(c)
    bpy.data.curves.remove(c2)
    bpy.data.meshes.remove(me)
    xs = [p[0] for p in v] or [0]
    ys = [p[1] for p in v] or [0]
    mid = (min(ys) + max(ys)) / 2
    v = [(x, y - mid, z) for x, y, z in v]
    _letters[key] = (v, f, max(xs) - min(xs))
    return _letters[key]


# ------------------------------------------------------------------------------------------------------------- finishing
_RAYS = []
for _i in range(28):               # cosine spread over the half ball
    _t, _u = _i * 2.399963, (_i + 0.5) / 28
    _RAYS.append(Vector((math.cos(_t) * math.sqrt(_u), math.sin(_t) * math.sqrt(_u), math.sqrt(1 - _u))))


def mesh_of(k):
    """role -> (positions, normals, uv, uv2, colors, indices) of one detail level."""
    v = np.array([tuple(p) for p in k.v], float)
    faces = k.f
    norms, areas = [], []
    at = {}                          # (part, corner) -> faces
    for n, (idx, _uv, _m, _e, part, _p) in enumerate(faces):
        q = _newell([k.v[i] for i in idx])
        a = q.length
        norms.append(q / a if a > 0 else Vector((0, 1, 0)))
        areas.append(a)
        for i in idx:
            at.setdefault((part, i), []).append(n)
    tree_v, tree_f = [tuple(p) for p in k.v], [f[0] for f in faces if not f[2].glass and f[2].role != "ink"]
    lo, hi = v.min(0), v.max(0)
    span = float(np.linalg.norm(hi - lo))
    if k.floor:
        b = len(tree_v)
        s = span * 3
        y = float(lo[1]) - 0.002
        tree_v += [(-s, y, -s), (-s, y, s), (s, y, s), (s, y, -s)]
        tree_f.append([b, b + 1, b + 2, b + 3])
    tree = BVHTree.FromPolygons(tree_v, tree_f, epsilon=0.0)
    far = min(max(span * 0.35, 0.05), 0.9)
    lit = {}

    def light(p, n):
        key = (round(p.x, 3), round(p.y, 3), round(p.z, 3), round(n.x, 1), round(n.y, 1), round(n.z, 1))
        if key in lit:
            return lit[key]
        t = n.cross(Vector((0, 1, 0)) if abs(n.y) < 0.9 else Vector((1, 0, 0))).normalized()
        b = n.cross(t)
        start = p + n * max(far * 0.012, 0.0015)
        got = 0.0
        rays = _RAYS if k.lod == 0 else _RAYS[::2]
        for q in rays:
            hit = tree.ray_cast(start, t * q.x + b * q.y + n * q.z, far)
            got += 1.0 if hit[0] is None else min(hit[3] / far, 1.0) ** 0.8
        lit[key] = got / len(rays)
        return lit[key]

    out = {}
    for n, (idx, uv, m, edge, part, pr) in enumerate(faces):
        role = "glass" if m.glass else m.role
        o = out.setdefault(role, ([], []))
        cos = k.parts_angle[part]
        rows = []
        for c, i in enumerate(idx):
            s = Vector((0, 0, 0))
            for g in at[(part, i)]:
                if g == n or norms[g].dot(norms[n]) > cos:
                    s += norms[g] * areas[g]
            s = s.normalized() if s.length > 0 else norms[n]
            u, w = uv[c]
            if pr:
                p = PRINTS[pr]
                u, w = p[1] + (p[3] - p[1]) * min(max(u, 0), 1), p[4] + (p[2] - p[4]) * min(max(w, 0), 1)
                lay = 64 + p[0] + min(max(m.wear, 0), 1) * 0.49
            else:
                lay = m.layer + (m.wear * 0.49 if edge else 0.0)
            rows.append((*k.v[i], *s, u, w, lay, m.glow, *(m.tint(k.v[i]) if m.tint else m.color), 0.15 + 0.85 * light(k.v[i], s)))
        # Fan, from the corner that gives the fattest triangles for quads.
        tri = [(0, 1, 2), (0, 2, 3)] if len(rows) == 4 else None
        if tri and (k.v[idx[0]] - k.v[idx[2]]).length > (k.v[idx[1]] - k.v[idx[3]]).length:
            tri = [(1, 2, 3), (1, 3, 0)]
        if tri is None:
            if len(rows) == 3:
                tri = [(0, 1, 2)]
            else:
                from mathutils.geometry import tessellate_polygon
                tri = []
                for t in tessellate_polygon([[k.v[i] for i in idx]]):
                    a, b, c = (k.v[idx[x]] for x in t)
                    tri.append(t if (b - a).cross(c - a).dot(norms[n]) > 0 else t[::-1])
        base = len(o[0])
        o[0].extend(rows)
        o[1].extend(base + x for t in tri for x in t)
    done = {}
    for role, (rows, ind) in out.items():
        r = np.array(rows, float)
        # Steps that are powers of two: the files pack much smaller.
        for a, b, q in ((0, 3, 8192), (3, 6, 256), (6, 8, 8192), (8, 10, 256), (10, 13, 1024), (13, 14, 64)):
            r[:, a:b] = np.round(r[:, a:b] * q) / q
        uniq, inv = np.unique(r, axis=0, return_inverse=True)
        inv = inv.reshape(-1)[np.array(ind, int)].reshape(-1, 3)
        inv = inv[(inv[:, 0] != inv[:, 1]) & (inv[:, 1] != inv[:, 2]) & (inv[:, 0] != inv[:, 2])]
        # Corners in the order the triangles use them, which is kinder to the graphics card.
        order = np.full(len(uniq), -1, int)
        seq = []
        for i in inv.reshape(-1):
            if order[i] < 0:
                order[i] = len(seq)
                seq.append(i)
        u = uniq[seq]
        nn = u[:, 3:6]
        done[role] = (u[:, 0:3], nn, u[:, 6:8], u[:, 8:10], u[:, 10:14], order[inv])
    return done, lo, hi


def write_glb(path, name, levels):
    """levels: what mesh_of gave for each detail level."""
    blob, views, acc, meshes, nodes, mats, mat_no = bytearray(), [], [], [], [], [], {}

    def put(a, kind, target, comp):
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
        blob.extend(a.tobytes())
        row = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a) if kind != "SCALAR" else a.size, "type": kind}
        if kind == "VEC3" and target == 34962:
            row["min"], row["max"] = [float(x) for x in a.min(0)], [float(x) for x in a.max(0)]
        acc.append(row)
        return len(acc) - 1

    def mat(role):
        n = "kit" + (":" + role if role else "")
        if n not in mat_no:
            mat_no[n] = len(mats)
            m = {"name": n, "pbrMetallicRoughness": {"metallicFactor": 0.0, "roughnessFactor": 0.6}}
            if role in ("glass", "ink"):
                m["alphaMode"] = "BLEND"
            mats.append(m)
        return mat_no[n]

    tris = []
    for lod, (done, _lo, _hi) in enumerate(levels):
        prims, count = [], 0
        for role in sorted(done):
            p, n, uv, uv2, c, i = done[role]
            count += len(i)
            at = {"POSITION": put(p.astype("<f4"), "VEC3", 34962, 5126), "NORMAL": put(n.astype("<f4"), "VEC3", 34962, 5126), "TEXCOORD_0": put(uv.astype("<f4"), "VEC2", 34962, 5126),
                  "TEXCOORD_1": put(uv2.astype("<f4"), "VEC2", 34962, 5126), "COLOR_0": put(c.astype("<f4"), "VEC4", 34962, 5126)}
            prims.append({"attributes": at, "indices": put(i.astype("<u4").reshape(-1), "SCALAR", 34963, 5125), "material": mat(role)})
        tris.append(count)
        meshes.append({"name": "%s_LOD%d" % (name, lod), "primitives": prims})
        nodes.append({"name": "%s_LOD%d" % (name, lod), "mesh": len(meshes) - 1})
    lo, hi = levels[0][1], levels[0][2]
    v = np.array([[(lo, hi)[(n >> a) & 1][a] for a in range(3)] for n in range(8)], "<f4")
    f = np.array([0, 4, 6, 0, 6, 2, 1, 3, 7, 1, 7, 5, 0, 1, 5, 0, 5, 4, 2, 6, 7, 2, 7, 3, 0, 2, 3, 0, 3, 1, 4, 5, 7, 4, 7, 6], "<u4")
    meshes.append({"name": name + "-colonly", "primitives": [{"attributes": {"POSITION": put(v, "VEC3", 34962, 5126)}, "indices": put(f, "SCALAR", 34963, 5125)}]})
    nodes.append({"name": name + "-colonly", "mesh": len(meshes) - 1})
    while len(blob) % 4:
        blob.append(0)
    doc = {"asset": {"version": "2.0", "generator": "rainshadow kit"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes, "materials": mats,
           "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    j = json.dumps(doc, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(j) + 8 + len(blob)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob)
    # Packed: 7 times smaller on the disk and in the repo. tools/blender/preview.py --unpack gives plain .glb files.
    data = gzip.compress(data, 9, mtime=0)
    if not os.path.exists(path) or open(path, "rb").read() != data:
        with open(path, "wb") as g:
            g.write(data)
    return tris, [round(float(x), 4) for x in lo], [round(float(x), 4) for x in hi]


def build(fn, path, name, seed=None):
    levels = []
    for lod in range(3):
        k = Kit(name, lod, seed or name)
        fn(k)
        levels.append(mesh_of(k))
    return write_glb(path, name, levels)
