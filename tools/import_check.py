"""Checks models, textures and sounds on their way in. Nothing gets into the game that fails here.

    python tools/import_check.py                    everything under assets/
    python tools/import_check.py assets/props/x.glb just these

Models live in assets/<kind>/ as .glb with meshes called <part>_LOD0, _LOD1, _LOD2 and a <part>-col (or -colonly), or as
.glb.gz from tools/blender/build.py, which only need the three levels (docs/systems/models.md).
Limits per kind: data/assets/budgets.json. Sources: data/assets/credits.json, data/audio/credits.json.
Exit code = number of problems. Plain Python, no packages.
"""
import gzip
import json
import math
import os
import re
import struct
import sys
import zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
AUDIO = (".wav", ".ogg", ".mp3")
LICENSES = ("own", "CC0", "CC-BY-4.0", "bought")
SIZE = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
CODE = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
SLACK = 1.1                 # on texel density
UNNAMED = re.compile(r"^(material|default|mat|lambert|phong)?[ ._]*\d*$", re.I)


def table(root, path):
    with open(os.path.join(root, path), encoding="utf-8") as f:
        return {k: v for k, v in json.load(f).items() if not k.startswith("_")}


class Glb:
    def __init__(self, data):
        if len(data) < 20 or data[:4] != b"glTF":
            raise ValueError("not a .glb file")
        n = struct.unpack_from("<I", data, 12)[0]
        self.doc = json.loads(data[20:20 + n])
        at = 20 + n
        self.bin = data[at + 8:at + 8 + struct.unpack_from("<I", data, at)[0]] if len(data) > at + 8 else b""

    def view(self, i):
        v = self.doc["bufferViews"][i]
        at = v.get("byteOffset", 0)
        return self.bin[at:at + v["byteLength"]], v.get("byteStride", 0)

    def read(self, i):
        a = self.doc["accessors"][i]
        raw, stride = self.view(a["bufferView"])
        w = WIDTH[a["type"]]
        kind = a["componentType"]
        step = stride or w * SIZE[kind]
        at = a.get("byteOffset", 0)
        rows = [struct.unpack_from("<%d%s" % (w, CODE[kind]), raw, at + k * step) for k in range(a["count"])]
        if kind != 5126 and a.get("normalized"):
            top = {5120: 127, 5121: 255, 5122: 32767, 5123: 65535}[kind]
            rows = [tuple(x / top for x in r) for r in rows]
        return rows

    def image_size(self, i):
        img = self.doc["images"][i]
        if "bufferView" not in img:
            return None
        return picture_size(self.view(img["bufferView"])[0])


def picture_size(b):
    if b[:8] == b"\x89PNG\r\n\x1a\n":
        return struct.unpack_from(">II", b, 16)
    if b[:2] == b"\xff\xd8":
        at = 2
        while at + 9 < len(b):
            mark, n = b[at + 1], struct.unpack_from(">H", b, at + 2)[0]
            if 0xC0 <= mark <= 0xCF and mark not in (0xC4, 0xC8, 0xCC):
                h, w = struct.unpack_from(">HH", b, at + 5)
                return w, h
            at += 2 + n
    return None


def power_of_two(n):
    return n > 0 and n & (n - 1) == 0


def scales(doc):
    """How much bigger each mesh gets drawn than it was modeled, through its node's parents."""
    out = {}

    def walk(i, k):
        node = doc["nodes"][i]
        s = node.get("scale", (1, 1, 1))
        if "matrix" in node:
            m = node["matrix"]
            s = [math.sqrt(sum(m[c * 4 + r] ** 2 for r in range(3))) for c in range(3)]
        k = k * abs(s[0] * s[1] * s[2]) ** (1 / 3)
        if "mesh" in node:
            out[i] = k
        for c in node.get("children", []):
            walk(c, k)

    roots = doc.get("scenes", [{}])[doc.get("scene", 0)].get("nodes", [])
    for r in roots:
        walk(r, 1.0)
    return out


ROLES = ("kit", "kit:a", "kit:b", "kit:cloth", "kit:wood", "kit:glass", "kit:ink")
NEEDS = ("POSITION", "NORMAL", "TEXCOORD_0", "TEXCOORD_1", "COLOR_0")


def check_packed(path, kind, budgets, layers):
    """One of tools/blender/build.py's. layers = (how many the kit set has, how many the prints)."""
    if "packed" not in budgets.get(kind, {}):
        return ["no such kind of packed model: '%s'" % kind]
    try:
        with gzip.open(path) as f:
            g = Glb(f.read())
        doc = g.doc
        bad = []
        if len(doc["meshes"]) < 3 or [n["name"][-5:] for n in doc["nodes"][:3]] != ["_LOD0", "_LOD1", "_LOD2"]:
            return ["has to have the meshes _LOD0, _LOD1, _LOD2 in that order"]
        for lod, mesh in enumerate(doc["meshes"][:3]):
            tris = 0
            for p in mesh["primitives"]:
                gone = [a for a in NEEDS if a not in p["attributes"]]
                if gone:
                    bad.append("LOD%d has no %s" % (lod, ", ".join(gone)))
                    continue
                n, many = doc["accessors"][p["indices"]]["count"], doc["accessors"][p["attributes"]["POSITION"]]["count"]
                tris += n // 3
                if doc["materials"][p["material"]]["name"] not in ROLES:
                    bad.append("material '%s' isn't one of %s" % (doc["materials"][p["material"]]["name"], ", ".join(ROLES)))
                raw = g.view(doc["accessors"][p["indices"]]["bufferView"])[0]
                if max(struct.unpack_from("<%dI" % n, raw)) >= many:
                    bad.append("LOD%d points at corners it doesn't have" % lod)
                raw = g.view(doc["accessors"][p["attributes"]["TEXCOORD_1"]]["bufferView"])[0]
                worn = {int(x + 0.001) for x in struct.unpack_from("<%df" % (many * 2), raw)[::2]}
                odd = sorted(x for x in worn if not (0 <= x < layers[0] or 64 <= x < 64 + layers[1]))
                if odd:
                    bad.append("LOD%d wears a texture nobody made: %s" % (lod, odd))
            if tris == 0:
                bad.append("LOD%d is empty" % lod)
            elif tris > budgets[kind]["packed"][lod]:
                bad.append("LOD%d has %d triangles, %s may have %d" % (lod, tris, kind, budgets[kind]["packed"][lod]))
        return bad
    except (ValueError, KeyError, IndexError, EOFError, OSError, struct.error, zlib.error) as e:
        return ["can't be read: %s" % e]


def check_model(path, kind, budgets, materials):
    bad = []
    if "lod0" not in budgets.get(kind, {}):
        return ["no such kind of asset: '%s' (have: %s)" % (kind, ", ".join(budgets))]
    want = budgets[kind]
    try:
        with open(path, "rb") as f:
            g = Glb(f.read())
    except (ValueError, KeyError, struct.error) as e:
        return ["can't be read: %s" % e]
    doc = g.doc
    tris = [0, 0, 0]
    collider = False
    spread = []             # (px per meter, area) of every lod0 triangle that has a texture
    for i, k in scales(doc).items():
        node = doc["nodes"][i]
        name = node.get("name", "")
        if name.endswith(("-col", "-colonly", "-convcol", "-convcolonly")):
            collider = True
            continue
        m = re.search(r"_LOD(\d)$", name)
        if not m or int(m.group(1)) > 2:
            bad.append("mesh '%s' isn't called _LOD0, _LOD1, _LOD2 or -col" % name)
            continue
        lod = int(m.group(1))
        for p in doc["meshes"][node["mesh"]]["primitives"]:
            pos = g.read(p["attributes"]["POSITION"])
            idx = [r[0] for r in g.read(p["indices"])] if "indices" in p else list(range(len(pos)))
            tris[lod] += len(idx) // 3
            if lod == 0:
                size = texture_of(g, p, materials)
                if size and "TEXCOORD_0" in p["attributes"]:
                    spread += density(pos, g.read(p["attributes"]["TEXCOORD_0"]), idx, size, k)
    for lod in range(3):
        if tris[lod] == 0:
            bad.append("has no _LOD%d mesh" % lod)
        elif tris[lod] > want["lod%d" % lod]:
            bad.append("LOD%d has %d triangles, %s may have %d" % (lod, tris[lod], kind, want["lod%d" % lod]))
    if want["collider"] and not collider:
        bad.append("has no -col mesh to collide with")
    for n, m in enumerate(doc.get("materials", [])):
        if UNNAMED.match(m.get("name", "")):
            bad.append("material %d has no real name ('%s')" % (n, m.get("name", "")))
    for n, img in enumerate(doc.get("images", [])):
        size = g.image_size(n)
        what = "texture '%s'" % img.get("name", n)
        if size is None:
            bad.append("%s isn't packed into the file as PNG or JPEG" % what)
        elif not (power_of_two(size[0]) and power_of_two(size[1])):
            bad.append("%s is %d x %d, sides have to be powers of two" % ((what,) + tuple(size)))
        elif max(size) > want["texture"]:
            bad.append("%s is %d px, %s may have %d" % (what, max(size), kind, want["texture"]))
    if spread:
        mid = median(spread)
        lo, hi = want["density"]
        if not lo / SLACK <= mid <= hi * SLACK:
            bad.append("texel density is %.0f px/m, %s need %d to %d" % (mid, kind, lo, hi))
    elif tris[0]:
        bad.append("LOD0 has no texture coordinates or no texture to judge the density by")
    return bad


def texture_of(g, prim, materials):
    """(px across, px down) of what a primitive wears: its own texture, or a shared material's by name."""
    if "material" not in prim:
        return None
    m = g.doc["materials"][prim["material"]]
    row = materials.get(m.get("name", ""))
    if row:                 # these have their UVs in meters
        d = {"world": 256, "close": 512, "kit": 1024, "print": 1024}[row["density"]]
        return d, d
    tex = m.get("pbrMetallicRoughness", {}).get("baseColorTexture")
    if tex is None:
        return None
    return g.image_size(g.doc["textures"][tex["index"]]["source"])


def density(pos, uv, idx, size, scale):
    out = []
    for t in range(0, len(idx) - 2, 3):
        a, b, c = (pos[i] for i in idx[t:t + 3])
        u, v, w = (uv[i] for i in idx[t:t + 3])
        e = [b[k] - a[k] for k in range(3)]
        f = [c[k] - a[k] for k in range(3)]
        x = (e[1] * f[2] - e[2] * f[1], e[2] * f[0] - e[0] * f[2], e[0] * f[1] - e[1] * f[0])
        area = math.sqrt(sum(k * k for k in x)) * 0.5 * scale * scale
        flat = abs((v[0] - u[0]) * (w[1] - u[1]) - (w[0] - u[0]) * (v[1] - u[1])) * 0.5 * size[0] * size[1]
        if area > 1e-9:
            out.append((math.sqrt(flat / area), area))
    return out


def median(spread):
    spread = sorted(spread)
    half = sum(a for _, a in spread) / 2
    for d, a in spread:
        half -= a
        if half <= 0:
            return d
    return spread[-1][0]


def credited(path, credits):
    parts = path.split("/")
    for n in range(len(parts), 0, -1):
        row = credits.get("/".join(parts[:n]))
        if row is not None:
            missing = [k for k in ("author", "source", "license") if not row.get(k)]
            if missing:
                return "its credits row has no %s" % ", ".join(missing)
            if row["license"] not in LICENSES:
                return "license '%s' isn't one we use (%s)" % (row["license"], ", ".join(LICENSES))
            return None
    return "has no credits row"


def check(root=ROOT, only=None):
    """[(path, problem), ...]"""
    budgets = table(root, "data/assets/budgets.json")
    credits = table(root, "data/assets/credits.json")
    sounds = table(root, "data/audio/credits.json")
    materials = table(root, "data/materials/world.json")
    files = []
    for at, _, names in os.walk(os.path.join(root, "assets")):
        files += [os.path.relpath(os.path.join(at, n), root).replace(os.sep, "/") for n in names]
    if only:
        only = [os.path.relpath(os.path.abspath(p), root).replace(os.sep, "/") for p in only]
        gone = [(p, "doesn't exist under assets/") for p in only if p not in files]
        files = [f for f in files if f in only]
    else:
        gone = []
    out = gone
    layers = [sum(1 for r in materials.values() if r.get("set") == s) for s in ("kit", "prints")]
    models = [f for f in files if f.lower().endswith(".glb")]
    for f in sorted(files):
        low = f.lower()
        if low.endswith((".png", ".jpg")) and any(f.startswith(g[:-4] + "_") for g in models):
            continue        # Godot unpacks a model's textures next to it
        if low.endswith(AUDIO):
            why = credited(f, sounds)
            out += [(f, why)] if why else []
        elif low.endswith(".glb.gz"):
            why = credited(f, credits)
            out += [(f, why)] if why else []
            out += [(f, b) for b in check_packed(os.path.join(root, f), f.split("/")[1], budgets, layers)]
        elif low.endswith((".glb", ".png", ".jpg", ".jpeg")):
            why = credited(f, credits)
            out += [(f, why)] if why else []
            if low.endswith(".glb"):
                out += [(f, b) for b in check_model(os.path.join(root, f), f.split("/")[1], budgets, materials)]
            else:
                with open(os.path.join(root, f), "rb") as h:
                    size = picture_size(h.read())
                if size is None or not (power_of_two(size[0]) and power_of_two(size[1])):
                    out.append((f, "is %s, sides have to be powers of two" % ("%d x %d" % tuple(size) if size else "unreadable")))
    if not only:
        for row in list(credits) + list(sounds):
            if not os.path.exists(os.path.join(root, row)):
                out.append((row, "has a credits row but isn't there"))
    return out


if __name__ == "__main__":
    problems = check(only=sys.argv[1:])
    for path, why in problems:
        print("FAIL: %s: %s" % (path, why))
    print("IMPORT_CHECK %s" % ("ok" if not problems else "%d problems" % len(problems)))
    sys.exit(min(len(problems), 100))
